---
title: "TCP sockets"
description: "Addresses and ports, listening and accepting, connecting, a connection as a reader and a writer, and framing: deciding where one message ends in a stream of bytes."
group: "Networking"
order: 2
step: 56-tcp
---

# TCP sockets

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

Everything so far happens inside one program on one computer. The results are in `tour.db`, and only the game can
read them. With the map from [the last page](/guide/networking/55-how-networks-work) in hand, this one opens the game
up: a server that other programs connect to and ask, first from a terminal, later from a web browser. It's the
foundation for the last part of the course, where the server becomes a Socket.IO server.

The new program is called `board`. It's a third program in the project, like `stats`: it imports the rules (`sim`)
and none of the game.

## Addresses and ports

A program on the network is found by an **address** and a **port**:

- **The address** says which computer: `127.0.0.1` is always "this computer" (also called *localhost*), and
  `192.168.1.20` might be the one across the room.
- **The port** says which program on it: a number from 1 to 65535. Web servers use 80 and 443; the board uses
  7171.

```zig
const address = try std.Io.net.IpAddress.parse("127.0.0.1", 7171);
```

A server that listens on `127.0.0.1` can only be reached from the same computer. To be reachable from others, it
would listen on `0.0.0.0` (every network the computer is on), and then anyone on those networks can connect. That's
a decision to make on purpose, so the board listens on `127.0.0.1` unless told otherwise.

## TCP: a connection is a stream

**TCP** gives two programs a **connection**: a pair of byte streams, one each way. Bytes arrive in order, none
missing, none twice. If the network loses some, TCP sends them again without telling you. What TCP doesn't keep is
*messages*: write "top" and then "wins", and the other side may read "topwins", or "to" and then "pwins". It's a
stream, like a file being read, not a series of envelopes.

A server **listens** on an address and port, then **accepts** connections, one at a time:

```zig
var server = try address.listen(io, .{ .reuse_address = true });
defer server.deinit(io);
while (true) {
    const stream = try server.accept(io); // waits for someone to connect
    serveClient(io, gpa, db, stream);
}
```

`.reuse_address` lets the server start again right away on the same port after it stops (otherwise the system
holds the port for a minute or so). A client **connects**:

```zig
const stream = try address.connect(io, .{ .mode = .stream });
defer stream.close(io);
```

Either way you get a `Stream`, and a stream gives you a `std.Io.Reader` and a `std.Io.Writer`: the same interfaces
as the terminal and files. Everything from [Part 4](/guide/memory/16-talking-to-the-terminal) works on a network
connection:

```zig
var reader = stream.reader(io, &read_buf);
var writer = stream.writer(io, &write_buf);
const line = try reader.interface.takeDelimiter('\n'); // a line from the client
try writer.interface.print("{s} {d}\n", .{ rider, wins });
try writer.interface.flush();                          // nothing is sent until it's flushed
```

## Framing: where does a message end?

Since TCP is a stream, a protocol has to say where each message ends. That's **framing**, and there are three usual
ways:

| Framing | How | Used by |
|---|---|---|
| a delimiter | a message ends at a special byte, usually `\n` | the board, SMTP, Redis, many text protocols |
| a length first | a number saying how many bytes follow | most binary protocols, [WebSocket](/guide/networking/59-websocket) |
| a blank line, then a length | headers end at an empty line, a `Content-Length` says the rest | [HTTP](/guide/networking/58-http) |

The board's protocol is lines: one command per line, and a reply of one or more lines. A reply of several lines
needs framing of its own, so it ends with a line holding only `.`. That's an old trick (SMTP, 1982); the client
reads until it sees one.

```text
tour board: one command per line; try help
top Compile Pass
1. 21:10 Flush
2. 21:15 Buffer
3. 21:33 Buffer
.
wins
Buffer 2
Flush 1
.
jump
error: unknown command "jump"; try help
quit
bye
```

That's a real session, typed with `nc 127.0.0.1 7171` (`nc`, netcat, connects a terminal to a TCP port). A text
protocol is easy to try by hand and to debug: you can read it.

## What the network can do to you

A network connection fails in ways a file doesn't, and a server has to expect all of them:

- **The client disconnects**, maybe halfway through a line. `takeDelimiter` returns `null` (a clean close) or an
  error, and that client's connection ends. Only that client's.
- **A line never ends.** Someone sends a million bytes with no `\n`. The read buffer is the limit: 256 bytes, and a
  longer line is `error.StreamTooLong`, answered with `error: line too long`, and the connection closed. A server
  never lets a client decide how much memory it uses.
- **Line endings differ.** Windows tools and telnet send `\r\n`; the server trims the `\r`.

```zig
const raw = in.takeDelimiter('\n') catch |e| switch (e) {
    error.StreamTooLong => { // longer than the buffer: refuse it rather than grow without limit
        out.writeAll("error: line too long\n") catch {};
        out.flush() catch {};
        return;
    },
    else => return, // the connection broke
} orelse return; // the client closed the connection
```

`serveClient` returns nothing (`void`): whatever goes wrong with one client ends that client, and the server goes
back to `accept`.

## Testing a server

A test can be a real client of a real server, on this computer. Two rules keep that reliable:

- **Port 0.** Listening on port 0 asks the system for any free port; `server.socket.address.getPort()` says which.
  A fixed port would fail when something else is using it.
- **The server runs beside the test.** `io.concurrent(serveOne, ...)` starts the server side as a task of its own
  while the test, the client, carries on. (How that works is [the next page](/guide/networking/57-many-clients)'s.)

```zig
var server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
defer server.deinit(io);
var serving = try io.concurrent(serveOne, .{ io, &server, db });
defer serving.cancel(io) catch {};
const port = server.socket.address.getPort(); // the system picked a free one
```

::: tip Try it
Run `zig build board`, then in another terminal `nc 127.0.0.1 7171` (on Windows, `telnet 127.0.0.1 7171`). Ask it
things. Then connect a second `nc` while the first is still connected, and see what happens. The next page fixes it.
:::

## In the game

`build.zig` gets a third program:

<<< @/code/steps/56-tcp/build.zig#board

The protocol, in `src/board/protocol.zig`, knows nothing about sockets: it reads a line and writes a reply, so it's
tested with a fixed buffer:

<<< @/code/steps/56-tcp/src/board/protocol.zig#handle

The server, in `src/board/main.zig`:

<<< @/code/steps/56-tcp/src/board/main.zig#main

<<< @/code/steps/56-tcp/src/board/main.zig#client

The game's files (`src/board/` is new):

::: code-group
<<< @/code/steps/56-tcp/src/board/main.zig [board/main.zig]
<<< @/code/steps/56-tcp/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/56-tcp/build.zig [build.zig]
<<< @/code/steps/56-tcp/src/main.zig [main.zig]
<<< @/code/steps/56-tcp/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/56-tcp/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/56-tcp/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/56-tcp/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/56-tcp/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/56-tcp/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/56-tcp/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/56-tcp/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/56-tcp/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/56-tcp/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/56-tcp/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/56-tcp/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/56-tcp/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/56-tcp/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/56-tcp/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/56-tcp/src/stats.zig [stats.zig]
<<< @/code/steps/56-tcp/src/loop.zig [loop.zig]
<<< @/code/steps/56-tcp/src/keys.zig [keys.zig]
<<< @/code/steps/56-tcp/src/terminal.zig [terminal.zig]
<<< @/code/steps/56-tcp/src/screen.zig [screen.zig]
<<< @/code/steps/56-tcp/src/road.zig [road.zig]
<<< @/code/steps/56-tcp/src/input.zig [input.zig]
<<< @/code/steps/56-tcp/src/c/c.h [c/c.h]
<<< @/code/steps/56-tcp/src/c/pace.h [c/pace.h]
<<< @/code/steps/56-tcp/src/c/pace.c [c/pace.c]
<<< @/code/steps/56-tcp/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/56-tcp.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/networking/56-tcp-sockets) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
