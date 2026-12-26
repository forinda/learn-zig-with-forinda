---
title: "Many clients at once"
description: "Check your understanding of tasks and futures, Groups, cancellation, Select timeouts and mutexes."
group: "Networking"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 57-many-clients
competency: "I can serve many clients at once over TCP"
---

# Many clients at once

**Read first:** [Many clients at once](/guide/networking/57-many-clients) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz With one client at a time, why did a second client have to wait?
- [ ] The port only accepts one connection
- [x] The server was inside serveClient, reading the first client, and only called accept again when it left
- [ ] TCP allows one connection per port
- [ ] The database was locked

A task per client (in a Group) leaves the accept loop free to accept.
:::

::: quiz What happens when the server's task is cancelled?
- [ ] It stops instantly, wherever it is, and its defers are skipped
- [x] Every wait inside it returns error.Canceled, and it unwinds through its defers: the Group cancels each client, each closes its stream
- [ ] Only the accept loop stops; clients carry on
- [ ] Nothing until the next client connects

Cancellation is an error like any other, so cleanup is `defer` like any other.
:::

::: quiz Why is the database locked only around handleLine, not around the whole client loop?
- [ ] Locks can't be held across reads
- [x] A lock held while waiting for a slow client would keep every other client out
- [ ] handleLine is the only code that can fail
- [ ] SQLite requires it

Hold a lock for the shared work only.
:::

::: quiz Why does the idle-timeout race use select.concurrent and not select.async?
- [ ] concurrent is faster
- [x] async may run the function right there when no thread is free: the read would block, and the timeout would never start
- [ ] async can't be cancelled
- [ ] Select only has concurrent

On a machine with few cores the async version hung; `concurrent` either really runs at once or says it can't.
:::

## Predict

The test server is started with an idle time of 200 ms. A client connects, reads the greeting, and sends nothing.

::: quiz What does the client read next?
- [ ] Nothing, ever: the server waits for it
- [x] "bye: idle for too long", then the connection closes (end of stream)
- [ ] An error: the connection was reset
- [ ] The greeting again

The read and a 200 ms sleep race in a Select; the sleep wins, the read is cancelled.
:::

## Fix it

`nextLine`, tidied up:

```zig
var race: std.Io.Select(Race) = .init(io, &buf);
defer race.cancel();
```

```text
src/board/main.zig:120:22: error: value of type '?main.nextLine.Race' ignored
```

::: quiz What's wrong?
- [ ] Select can't be cancelled in a defer
- [ ] Race needs a third field
- [x] cancel returns the loser's result if it finished anyway; it must be called until it returns null: defer while (race.cancel()) |_| {}
- [ ] The defer must come after await

Zig won't let a value be dropped silently, and here the value means "there was more to clean up".
:::

## Build it

### Exercise

A limit: at most 8 clients at once. The 9th to connect gets `busy: try again later` and is closed, and the
others carry on. Count clients in `Shared` (under the mutex, or with `std.atomic.Value`), up when a client's task
starts, down in a `defer` when it ends. Tests first: 8 clients connect and are greeted; the 9th reads `busy`; when one
of the 8 leaves, a new one gets in.

```sh
zig build test --summary all
```
