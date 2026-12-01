---
title: "Engine.IO"
description: "Check your understanding of Socket.IO's two layers, Engine.IO packets, the heartbeat, atomics and one writer per connection."
group: "Socket.IO and a web server"
order: 1
layout: /src/layouts/lesson.tscl
steps: true
minutes: 20
step: 60-engine-io
competency: "I can implement a real protocol from its specification"
---

# Engine.IO

**Read first:** [Engine.IO](/guide/socket-io/60-engine-io) in the Guide. This lesson checks you understood it.

## Recall

::: quiz What does Engine.IO do that Socket.IO doesn't?
- [ ] Names events and matches answers to questions
- [x] Keeps a connection up and carries messages: open, ping/pong, close, over whichever transport works
- [ ] Encrypts the messages
- [ ] Groups sockets into rooms

Engine.IO is the connection; Socket.IO is what the messages mean.
:::

::: quiz Why is the heartbeat a separate task from reading?
- [ ] Pings must be sent from another thread for TCP to accept them
- [x] It has to act while reading is waiting for a message: send a ping every interval, and end the connection if no pong comes
- [ ] So it can be cancelled separately
- [ ] Reading and writing can't happen in one task

The two race in a Select: whichever ends first (the client closed, or stopped answering) ends the connection.
:::

::: quiz Why does each connection have a write lock?
- [ ] WebSockets allow one write per second
- [ ] To stop the client writing while the server writes
- [x] Several tasks write to it (heartbeat, replies, broadcasts), and a frame is several writes: without the lock two frames could interleave
- [ ] The lock makes writes faster

Whatever several tasks share gets a lock, held for exactly one whole frame.
:::

## Predict

The server pings every 25 s and waits 20 s for a pong. A client answers the ping at 25 s, then its laptop is closed
at 30 s, without a word to the server.

::: quiz When does the server end the connection?
- [ ] At 30 s
- [ ] At 50 s
- [x] At 70 s: the next ping goes at 50 s, and no pong by 70 s
- [ ] Never: TCP would tell it

TCP doesn't notice a quietly dead connection; that's what the heartbeat is for. The worst case is interval plus timeout.
:::

## Fix it

`readLoop`'s packet types, one missing:

```zig
switch (frame.payload[0]) {
    '4' => on_message(conn, data),
    '1' => return, // the client is closing
    else => return error.BadPacket,
}
```

```text
error: 'main.test.Engine.IO: pings answered keep the connection; unanswered, it's closed' failed:
       /home/forinda/sdk/zig/lib/std/Io/net.zig:1376:17: 0x1266f7a in readVec (std.zig)
                       return error.EndOfStream;
```

::: quiz What's wrong?
- [ ] The client must send pongs as WebSocket pong frames
- [x] '3' (pong) isn't handled: the client's first pong is a "bad packet" and the server hangs up, so a client that answers is dropped
- [ ] The heartbeat starts too early
- [ ] on_message should handle pongs

`'3' => conn.pong.store(true, .release),` is how the reading task tells the heartbeat a pong came.
:::

## Build it

### Exercise

Make the heartbeat configurable from the command line: `zig build board -- --ping 10 --ping-timeout 5` (seconds),
checked to be between 1 and 300. The open packet must announce the values in use. Tests first: the open packet says
what was asked; a value of 0 or 301 is refused with the usage line.

```sh
zig build test --summary all
```
