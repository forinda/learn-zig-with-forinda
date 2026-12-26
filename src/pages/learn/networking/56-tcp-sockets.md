---
title: "TCP sockets"
description: "Check your understanding of addresses and ports, listen/accept/connect, streams, and framing."
group: "Networking"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 56-tcp
competency: "I can serve many clients at once over TCP"
---

# TCP sockets

**Read first:** [TCP sockets](/guide/networking/56-tcp-sockets) in the Guide. This lesson checks you understood it.

## Recall

::: quiz A client writes "top" and then "wins" on a TCP connection. What can the server read?
- [ ] Always "top", then "wins": TCP keeps messages apart
- [x] Any split of "topwins": TCP is a stream of bytes in order, with no message boundaries
- [ ] "wins" first, sometimes: TCP may reorder
- [ ] Only "top": the second is lost without an ack

So a protocol frames its messages itself: the board ends each line with \n.
:::

::: quiz Why does the board listen on 127.0.0.1 by default?
- [ ] 127.0.0.1 is faster
- [x] Only this computer can connect; being reachable from the network should be decided on purpose
- [ ] Port 7171 only works on 127.0.0.1
- [ ] Browsers can't reach 0.0.0.0

`0.0.0.0` would accept connections from every network the computer is on.
:::

::: quiz Why do the tests listen on port 0?
- [ ] Port 0 is reserved for tests
- [ ] It's faster
- [x] The system picks any free port, so a test never fails because something else is using a fixed one
- [ ] Port 0 only accepts connections from the same program

`server.socket.address.getPort()` says which port it got.
:::

## Predict

The board's database has results for Compile Pass and Linker Loop only.

```text
top Heap Hill
```

::: quiz What does the board reply?
- [ ] error: no such course
- [ ] nothing at all
- [x] a line holding only "."
- [ ] the top five of every course

No rows is an empty reply, not an error, and every multi-line reply ends with ".", including an empty one.
:::

## Fix it

`handleLine`'s `top` command:

```zig
for (try results.fastest(db, arena, words.rest(), 5), 1..) |row, place| {
    try out.print("{d}. ", .{place});
    try printTime(out, row.time_s);
    try out.print(" {s}\n", .{row.rider});
}
```

```text
error: 'protocol.test.top: a course's fastest wins, fastest first' failed:
       ====== expected this output: =========
       1. 20:50 Flush
       2. 21:10 Heap
       .
       ======== instead found this: =========
       1. 20:50 Flush
       2. 21:10 Heap
```

::: quiz Why does the missing line matter to a client, not just the test?
- [ ] It doesn't: the rows are all there
- [x] Without the "." line a client can't tell the reply has ended, and waits forever for more
- [ ] The client will read the next reply as part of this one, and that's fine
- [ ] TCP adds the "." itself

The `.` is the framing for a reply of several lines: `try out.writeAll(".\n");` after the loop.
:::

## Build it

### Exercise

A `best <rider>` command: that rider's best time on each course (`results.personalBests`), one per line, ended by a
`.` line. Update `help`. Tests first, in `protocol.zig`: a rider with wins on two courses; a rider with none (just
`.`); `best` with no name (an error line, not a crash).

```sh
zig build test --summary all
```
