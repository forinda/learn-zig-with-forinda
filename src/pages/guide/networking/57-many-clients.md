---
title: "Many clients at once"
description: "Tasks with std.Io: io.concurrent and futures, a Group for many tasks, Select for racing two (timeouts), cancellation, and protecting shared state with a Mutex."
group: "Networking"
order: 3
step: 57-many-clients
---

# Many clients at once

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

The board from the last step has a flaw you can see with two terminals: while one client is connected, the next
waits. The server is in `serveClient`, reading the first client's next line, and won't call `accept` again until
that client leaves. One slow or idle client, and nobody else gets in.

A server must do many things at once: talk to each client, and keep accepting new ones. This page is about how Zig
does that with `std.Io`, and about the two problems that come with it: clients that never leave, and two tasks
touching the same thing.

## Tasks

A **task** is a function call that runs alongside the code that started it. `io.concurrent` starts one and returns
a **future**, a handle to its result:

```zig
var serving = try io.concurrent(serve, .{ io, gpa, &server, &shared, idle });
defer serving.cancel(io) catch {};
// ...this code carries on while serve runs...
```

`future.await(io)` waits for the result; `future.cancel(io)` asks the task to stop, then waits for it. A future must
be awaited or cancelled, like memory must be freed: `defer future.cancel(io)` right after starting it is the habit.

How tasks actually run depends on the `Io` you were given. With the default (`std.Io.Threaded`, what
`std.process.Init` provides), they run on **threads**: really at the same time, on several CPU cores. Other `Io`
implementations can run them differently (one thread, switching at each wait). Code written against `std.Io` works
with any of them, which is the point of passing `io` around.

## A Group: one task per client

A server doesn't have one task: it has one per client, and doesn't know how many. A `std.Io.Group` holds any number
of tasks, and cancels or awaits them all at once:

```zig
pub fn serve(io: std.Io, gpa: std.mem.Allocator, server: *net.Server, shared: *Shared, idle: std.Io.Duration) !void {
    var clients: std.Io.Group = .init;
    defer clients.cancel(io);
    while (true) {
        const stream = try server.accept(io);
        clients.concurrent(io, serveClient, .{ io, gpa, shared, stream, idle }) catch {
            stream.close(io); // no room for another task: turn this client away rather than stop serving
        };
    }
}
```

The accept loop only accepts. Each client is handed to a task of its own, and the loop goes straight back to
`accept`. And `defer clients.cancel(io)` means that however `serve` ends, every client task ends with it.

## Cancellation

Stopping a server is harder than starting one. It's in the middle of `accept`, waiting; its clients are in the
middle of reading. In Zig you **cancel** the task: every wait inside it (`accept`, a read, a sleep, locking a mutex)
returns `error.Canceled`, and the task unwinds through its `defer`s like any other error:

```zig
t.serving.cancel(io) catch {}; // cancels the accept loop and every client still connected
```

`accept` returns `error.Canceled`, `serve` returns it, its `defer clients.cancel(io)` cancels every client's task,
and each client's `defer stream.close(io)` closes its connection. Nothing is left running, nothing leaks. The tests
do exactly this at the end of each one.

What a task must not do is ignore `error.Canceled`. Catching it and carrying on makes a task that can't be
stopped.

## Timeouts: racing two tasks

A client that connects and says nothing would keep its task forever. The server needs a **timeout**: the next line,
or give up after 30 seconds. That's two things waiting at once, reading and sleeping, and whichever finishes first
wins. `std.Io.Select` runs that race:

```zig
const Race = union(enum) {
    line: error{ ReadFailed, StreamTooLong }!?[]u8,
    timeout: std.Io.Cancelable!void,
};
var buf: [2]Race = undefined;
var race: std.Io.Select(Race) = .init(io, &buf);
defer while (race.cancel()) |_| {}; // cancel whichever is still running, and wait for it to finish
try race.concurrent(.line, std.Io.Reader.takeDelimiter, .{ in, '\n' });
try race.concurrent(.timeout, std.Io.sleep, .{ io, idle, .awake });
return switch (try race.await()) {
    .line => |line| line,
    .timeout => error.Idle,
};
```

A tagged union says what each racer returns. `await` gives the first to finish, and the `defer` cancels the loser.
`cancel` returns the loser's result if it finished anyway, so it's called until there's nothing left. The client
that said nothing gets a goodbye:

```text
bye: idle for too long
```

The same pattern turns any wait into one with a time limit, and the Socket.IO server uses it for its heartbeat.

### async or concurrent?

`std.Io` has two ways to start a task, and the difference broke this very code on the course's own test machines:

| Call | Promises | When it can't get a thread |
|---|---|---|
| `io.async`, `select.async` | the function will run, maybe at the same time | runs it **right there**, before returning |
| `io.concurrent`, `select.concurrent` | the function runs **at the same time** as you | returns `error.ConcurrencyUnavailable` |

`async` is for work that's fine either way: computing two things you'll wait for anyway. With `Io.Threaded`, at most
one task per CPU core (less one) runs that way; past that, `async` simply calls the function. The first version of
this page used `select.async` for the race. On a laptop with 12 cores it always got threads, and every test passed.
On a CI machine with a few cores, a couple of connected clients used them up, and the next `async(.line, ...)` ran the read
right there: it waited for a line that a silent client never sends, the timeout racer never started, and the tests
hung or failed. Running the tests with `taskset -c 0-2` (three cores) showed it on the laptop too.

A race only works if both racers really run at once, so it needs `concurrent`. The rule: **use `concurrent` when
correctness depends on the other task running at the same time** (a timeout, a reader and a writer, a server's
clients); `async` when it only makes things faster.

## Shared state needs a lock

Every client's task uses the same database. With tasks on threads, two of them can be inside SQLite at the same
moment. SQLite was built without its own locks (`SQLITE_THREADSAFE=0`, [Part 10](/guide/c-libraries/52-a-c-library-sqlite)),
so two threads in it at once corrupt its memory: crashes that happen once in a thousand runs, and never in the
debugger.

A **mutex** (mutual exclusion) lets one task in at a time. Others that ask wait until it's free:

```zig
shared.mutex.lock(io) catch return; // error.Canceled: the server is stopping
const next = protocol.handleLine(gpa, shared.db, line, out) catch |e| blk: {
    out.print("error: {s}\n", .{@errorName(e)}) catch {};
    break :blk .more;
};
shared.mutex.unlock(io);
```

The rules that keep a mutex from becoming the next bug:

- **Lock what's shared, and only that.** The mutex sits next to the thing it protects, in `Shared`, so nobody
  reaches the database without seeing it.
- **Hold it briefly.** The lock covers the database work, not the reading or the flushing: a slow client mustn't
  keep everyone else out.
- **Always unlock.** Every path out of the locked part unlocks, errors included. (Here `handleLine`'s errors are
  caught inside it; elsewhere, `defer mutex.unlock(io)` straight after the lock.)

The alternative is **not sharing**: each task opens its own database connection, or one task owns the database and
the others send it requests. Sharing with a lock is the simplest when the shared work is small, as it is here.

::: tip Try it
Run `zig build board`, connect two `nc`s at once, and ask both. Then connect one and wait 30 seconds. Then stop the
board with Ctrl-C while both are connected.
:::

## In the game

The server, a task per client:

<<< @/code/steps/57-many-clients/src/board/main.zig#serve

the race against the idle time:

<<< @/code/steps/57-many-clients/src/board/main.zig#idle

and the lock around the database:

<<< @/code/steps/57-many-clients/src/board/main.zig#lock

The tests run a real server on port 0 and talk to it: two clients at once (the second is answered while the first
is still connected), a silent client dropped after 200 ms, and the whole server cancelled at the end of each.

The game's files (`board/main.zig` changed):

::: code-group
<<< @/code/steps/57-many-clients/src/board/main.zig [board/main.zig]
<<< @/code/steps/57-many-clients/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/57-many-clients/build.zig [build.zig]
<<< @/code/steps/57-many-clients/src/main.zig [main.zig]
<<< @/code/steps/57-many-clients/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/57-many-clients/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/57-many-clients/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/57-many-clients/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/57-many-clients/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/57-many-clients/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/57-many-clients/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/57-many-clients/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/57-many-clients/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/57-many-clients/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/57-many-clients/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/57-many-clients/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/57-many-clients/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/57-many-clients/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/57-many-clients/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/57-many-clients/src/stats.zig [stats.zig]
<<< @/code/steps/57-many-clients/src/loop.zig [loop.zig]
<<< @/code/steps/57-many-clients/src/keys.zig [keys.zig]
<<< @/code/steps/57-many-clients/src/terminal.zig [terminal.zig]
<<< @/code/steps/57-many-clients/src/screen.zig [screen.zig]
<<< @/code/steps/57-many-clients/src/road.zig [road.zig]
<<< @/code/steps/57-many-clients/src/input.zig [input.zig]
<<< @/code/steps/57-many-clients/src/c/c.h [c/c.h]
<<< @/code/steps/57-many-clients/src/c/pace.h [c/pace.h]
<<< @/code/steps/57-many-clients/src/c/pace.c [c/pace.c]
<<< @/code/steps/57-many-clients/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/57-many-clients.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/networking/57-many-clients) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
