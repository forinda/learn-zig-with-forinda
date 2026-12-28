---
title: "Engine.IO"
description: "What Socket.IO is and why it has two layers: reading a protocol from its specification, Engine.IO packets, session ids, and a heartbeat as its own task."
group: "Socket.IO and a web server"
order: 1
step: 60-engine-io
---

# Engine.IO

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

The board can already stream a race over a WebSocket. But every browser page that wants live data would need its
own little protocol on top: how to name messages, how to ask a question and get *its* answer back, how to notice a
connection that has quietly died. **Socket.IO** is the protocol most of the web uses for that, with clients for
browsers, phones and servers in a dozen languages. This part builds a Socket.IO server in Zig, from the
specification, and checks it against the real client. It's the course's final project.

<img class="lesson-art" src="/art/agama-live.svg" alt="Agama, the course's lizard, beside a browser window showing the race" width="400" height="300" />

## Two layers

Socket.IO is two protocols, one inside the other:

| Layer | Its job | Looks like |
|---|---|---|
| **Engine.IO** | a connection that stays up: open it, keep it alive, carry messages | `0{...}` open, `2`/`3` ping/pong, `4...` a message |
| **Socket.IO** | what the messages mean: named events, answers, namespaces, rooms | `2["tick",{...}]`, `21["watch",7]` |

Engine.IO hides the transport. It can run over a WebSocket, or over plain HTTP requests (**long-polling**) where
WebSockets are blocked, and switch between them. Socket.IO doesn't care which. This server uses the WebSocket
transport only, the one every current browser has. Long-polling is this part's Stretch.

## Reading a specification

A protocol you implement yourself is only as right as your reading of it. Two habits make that reading reliable:

- **Read the specification.** Engine.IO v4 and Socket.IO v5 are documented on socket.io, packet by packet.
- **Watch the reference implementation.** The official Node.js server was run, with a raw WebSocket client that
  logged every frame. That's the ground truth this part is tested against:

```text
server: 0{"sid":"a0oLaiyAC3k4iv5VAAAA","upgrades":[],"pingInterval":300,"pingTimeout":200,"maxPayload":1000000}
client: 40
server: 40{"sid":"lsu5i_hgOU0PnGMwAAAA"}
client: 421["start",{"seed":7}]
server: 42["hello",{"riders":8}]
server: 431[{"ok":true,"seed":7}]
server: 2
client: 3
```

The first character of each frame is an **Engine.IO packet type**. Messages (`4`) carry a Socket.IO packet: the
second character, and the rest. This page does Engine.IO; [the next](/guide/socket-io/61-socket-io-packets) does what's
inside.

## Engine.IO packets

| Type | Name | Sent by | Means |
|---|---|---|---|
| `0` | open | server, first | the session: its id, the heartbeat's timing, the largest message allowed |
| `1` | close | either | this session is over |
| `2` | ping | server | are you still there? |
| `3` | pong | client | yes |
| `4` | message | either | data for the layer above |

A client opens a WebSocket at `/socket.io/?EIO=4&transport=websocket` (the path and the protocol version are in the
address), and the server's first frame is the open packet:

```text
0{"sid":"Yfo0R7UJgOH-0fqgz4D0","upgrades":[],"pingInterval":25000,"pingTimeout":20000,"maxPayload":65536}
```

The **sid** (session id) names this connection: 15 random bytes, written as 20 characters of URL-safe base64. With
long-polling it's how separate HTTP requests are matched to one session; over a single WebSocket it's mostly an
identity for logs.

## A heartbeat is a task of its own

TCP doesn't notice a connection that has died quietly: a laptop closed, a phone gone into a tunnel. Nothing is sent,
nothing fails, and the server would keep the socket forever. Engine.IO's answer is a **heartbeat**: every
`pingInterval` the server sends `2`; if no `3` comes back within `pingTimeout`, the client is gone.

The heartbeat runs while the connection waits for messages, so it's a second task beside the reading one. They race,
with `Select` as in [Many clients at once](/guide/networking/57-many-clients), and whichever ends first ends the
connection (the client closed, or stopped answering):

```zig
const Ended = union(enum) { reading: anyerror!void, heartbeat: anyerror!void };
var buf: [2]Ended = undefined;
var race: std.Io.Select(Ended) = .init(io, &buf);
defer while (race.cancel()) |_| {};
try race.concurrent(.reading, readLoop, .{ &conn, in, options.max_payload, on_message });
try race.concurrent(.heartbeat, heartbeat, .{ &conn, options });
_ = try race.await();
```

The two tasks share one fact: has a pong come in since the last ping? The reading task sets it, the heartbeat reads
it, and they run on different threads. A plain `bool` written by one thread and read by another is a **data race**:
the reader might never see the change. `std.atomic.Value(bool)` makes each read and write a single, visible step:

```zig
fn heartbeat(conn: *Conn, options: Options) anyerror!void {
    while (true) {
        try conn.io.sleep(options.ping_interval, .awake);
        conn.pong.store(false, .release);
        try conn.send(.ping, "");
        try conn.io.sleep(options.ping_timeout, .awake);
        if (!conn.pong.load(.acquire)) return error.PingTimeout;
    }
}
```

(`.release` and `.acquire` say how the change is ordered with other memory: what was written before the store is
visible after the load. For a flag like this, that's the pair to use.)

## One writer at a time

Now two tasks write to one connection: the heartbeat sends pings while the reading side sends replies, and in a
moment broadcasts will join them. A WebSocket frame is several writes (a header, then the payload). Two tasks writing
at once could interleave them, and the client would read garbage. So each connection has a **write lock**, held for
exactly one whole frame:

```zig
pub fn send(conn: *Conn, kind: PacketType, data: []const u8) !void {
    try conn.write_lock.lock(conn.io);
    defer conn.write_lock.unlock(conn.io);
    try ws.writeHeader(conn.out, .text, 1 + data.len, false);
    try conn.out.writeByte(@intFromEnum(kind));
    try conn.out.writeAll(data);
    try conn.out.flush();
}
```

It's the same rule as the database's mutex: whatever several tasks share gets a lock, held as briefly as possible.

## Checked against the real thing

The tests use a small hand-written client (CI has no Node.js packages), but the real check is the official one,
`engine.io-client` (the layer under `socket.io-client`), run against the board:

```text
open, sid Yfo0R7UJgOH-0fqgz4D0 pingInterval 25000
message: hello from engine.io-client
still open after 2s: open
```

and left connected for 30 seconds:

```text
open
ping at 25 s (answered by the client)
after 30 s: open
```

The first try failed with `transport error`. The client's default path is `/engine.io/`, and Socket.IO's is
`/socket.io/`. The real client finds the mistakes your own tests share with your code.

::: tip Try it
Run `zig build board`, open the browser's developer tools on any page, and in the console:
`ws = new WebSocket("ws://127.0.0.1:8080/socket.io/?EIO=4&transport=websocket"); ws.onmessage = (e) => console.log(e.data)`.
You'll see the open packet, then a `2` every 25 seconds. Don't answer, and watch the server close it.
:::

## In the game

`src/board/sio/engine.zig`. The packets and the connection:

<<< @/code/steps/60-engine-io/src/board/sio/engine.zig#packet

<<< @/code/steps/60-engine-io/src/board/sio/engine.zig#conn

serving one, and reading:

<<< @/code/steps/60-engine-io/src/board/sio/engine.zig#serve

<<< @/code/steps/60-engine-io/src/board/sio/engine.zig#read

In `web.zig`, the WebSocket handshake from step 59 became a function both routes use, and `/socket.io/` checks the
version and transport before upgrading:

<<< @/code/steps/60-engine-io/src/board/web.zig#socket-io

(For now every message is sent straight back; the next step gives them meaning.)

The game's files (`sio/engine.zig` is new; `web.zig`, `ws.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/60-engine-io/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/60-engine-io/src/board/web.zig [board/web.zig]
<<< @/code/steps/60-engine-io/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/60-engine-io/src/board/main.zig [board/main.zig]
<<< @/code/steps/60-engine-io/src/board/http.zig [board/http.zig]
<<< @/code/steps/60-engine-io/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/60-engine-io/build.zig [build.zig]
<<< @/code/steps/60-engine-io/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/60-engine-io/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/60-engine-io/src/main.zig [main.zig]
<<< @/code/steps/60-engine-io/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/60-engine-io/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/60-engine-io/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/60-engine-io/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/60-engine-io/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/60-engine-io/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/60-engine-io/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/60-engine-io/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/60-engine-io/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/60-engine-io/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/60-engine-io/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/60-engine-io/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/60-engine-io/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/60-engine-io/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/60-engine-io/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/60-engine-io/src/stats.zig [stats.zig]
<<< @/code/steps/60-engine-io/src/loop.zig [loop.zig]
<<< @/code/steps/60-engine-io/src/keys.zig [keys.zig]
<<< @/code/steps/60-engine-io/src/terminal.zig [terminal.zig]
<<< @/code/steps/60-engine-io/src/screen.zig [screen.zig]
<<< @/code/steps/60-engine-io/src/road.zig [road.zig]
<<< @/code/steps/60-engine-io/src/input.zig [input.zig]
<<< @/code/steps/60-engine-io/src/c/c.h [c/c.h]
<<< @/code/steps/60-engine-io/src/c/pace.h [c/pace.h]
<<< @/code/steps/60-engine-io/src/c/pace.c [c/pace.c]
<<< @/code/steps/60-engine-io/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/60-engine-io.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/socket-io/60-engine-io) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
