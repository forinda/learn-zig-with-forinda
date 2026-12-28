---
title: "WebSocket"
description: "Upgrading an HTTP connection, the handshake's SHA-1 and base64, frames bit by bit with packed structs, lengths in network byte order, masking, and what a server must refuse."
group: "Networking"
order: 5
step: 59-websocket
---

# WebSocket

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

HTTP is a question and an answer: the browser asks, the server answers, done. To show a race as it happens, the
server needs to send without being asked, every second, for as long as the race lasts. **WebSocket** turns an HTTP
connection into exactly that: a two-way connection carrying **messages**, either side sending whenever it likes.
It's what the Socket.IO server in the next part runs on.

This page does it by hand, from the bits up. It's a small protocol, and a good one to learn binary protocols on:
byte order, bit fields, lengths of different sizes, and input that mustn't be trusted.

<img src="/shots/59-live-race.png" alt="The board's page in a browser, the eight riders' bars moving as the race streams in" width="700" height="520" />

## The upgrade

A WebSocket starts as an HTTP request, asking to change protocols:

```text
GET /live HTTP/1.1
Host: 127.0.0.1:8080
Upgrade: websocket
Connection: Upgrade
Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==
Sec-WebSocket-Version: 13

```

and the server agrees with status 101:

```text
HTTP/1.1 101 Switching Protocols
Upgrade: websocket
Connection: Upgrade
Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=

```

After that blank line it isn't HTTP any more: the same TCP connection carries WebSocket frames, both ways.

The `Sec-WebSocket-Accept` proves the server really speaks WebSocket. It isn't an HTTP server or a cache that happens
to answer 200. It's the client's key and a fixed string, hashed with **SHA-1** and written in **base64**:

```zig
pub fn acceptKey(key: []const u8, buf: *[28]u8) []const u8 {
    var sha1 = std.crypto.hash.Sha1.init(.{});
    sha1.update(key);
    sha1.update("258EAFA5-E914-47DA-95CA-C5AB0DC85B11"); // the same for every WebSocket server: RFC 6455
    var digest: [20]u8 = undefined;
    sha1.final(&digest);
    return std.base64.standard.Encoder.encode(buf, &digest);
}
```

The test checks it against the example in the WebSocket standard (RFC 6455): that key must give exactly
`s3pPLMBiTxaQ9kYGzzhZRbK+xOo=`. Specs with worked examples are a gift: use them as tests.

## A frame, bit by bit

A message travels as a **frame**: a small header, then the payload. The first two bytes:

```text
 byte 0:  F R R R O O O O     F: fin (last frame of a message), R: reserved, O: opcode
 byte 1:  M L L L L L L L     M: masked, L: length (0-125, or 126 / 127: a longer length follows)
```

The **opcode** says what the frame is: 1 text, 2 binary, 8 close, 9 ping, 10 pong. Zig can name those bits with a
**packed struct**, a struct whose fields are bits of one integer:

```zig
const Byte0 = packed struct(u8) { opcode: Opcode, reserved: u3 = 0, fin: bool = true };
const Byte1 = packed struct(u8) { len: u7, masked: bool };

try w.writeByte(@bitCast(Byte0{ .opcode = .text })); // 0x81
const b1: Byte1 = @bitCast(try r.takeByte());        // b1.masked, b1.len
```

`@bitCast` turns the struct into its `u8` and back: no shifting and masking by hand. One catch is the order. A
packed struct's first field is the **lowest** bit, and the RFC draws the byte from the **highest** bit down, so the
fields are written in the opposite order to the picture: opcode first (bits 0-3), fin last (bit 7).

## Lengths: three sizes, network byte order

Seven bits can say up to 125. Longer payloads put 126 there and the length in the next 2 bytes, or 127 and the next 8
bytes, in **big-endian**, the network's byte order ([Part 8](/guide/file-io/45-binary-files)):

```zig
if (payload.len < 126) {
    try w.writeByte(@bitCast(Byte1{ .len = @intCast(payload.len), .masked = false }));
} else if (payload.len <= std.math.maxInt(u16)) {
    try w.writeByte(@bitCast(Byte1{ .len = 126, .masked = false }));
    try w.writeInt(u16, @intCast(payload.len), .big);
} else {
    try w.writeByte(@bitCast(Byte1{ .len = 127, .masked = false }));
    try w.writeInt(u64, payload.len, .big);
}
```

| Payload | Header |
|---|---|
| "Hello" (5) | `81 05` |
| 300 bytes | `81 7E 01 2C` |
| 70 000 bytes | `82 7F 00 00 00 00 00 01 11 70` |

The live race's frames are about 200 bytes (eight riders' positions as JSON), so they take the 126 form. That
caught the board's own test out: it read only the short length form, and failed on the first real frame.

## Masking, and what to refuse

Frames from a browser are **masked**: four random bytes follow the length, and each payload byte is XORed with one
of them in turn. It isn't encryption (the key is right there). It stops a page's script from sending bytes that
look like something else to the caches and proxies a connection may pass through. A server **must** refuse an
unmasked frame from a client, and never masks its own.

Reading a client's frame is where the server meets untrusted bytes, so every claim is checked before anything is
done with it:

```zig
if (!b1.masked) return error.Unmasked;
const len: u64 = switch (b1.len) {
    126 => try r.takeInt(u16, .big),
    127 => try r.takeInt(u64, .big),
    else => b1.len,
};
if (len > buf.len) return error.FrameTooBig; // checked before reading or allocating anything
const mask = (try r.takeArray(4)).*;         // a copy: reading the payload may move the reader's buffer
```

A frame claiming a length of 9 223 372 036 854 775 807 bytes is refused in two bytes and costs nothing. Unknown
opcodes are refused too: a protocol that accepts what it doesn't understand can't change later without breaking.

## Streaming the race

With the handshake and frames, the live view is short. The server runs a seeded race (`/live?seed=7`, or a fresh
seed) at ten times real speed, and after each second of it sends every rider's position as a JSON text frame:

```text
{"clock":1,"riders":[{"name":"A","m":9.6},{"name":"B","m":10.5},{"name":"C","m":9.9},{"name":"D","m":10.1},...
{"clock":2,"riders":[{"name":"A","m":19.3},{"name":"B","m":21.0},{"name":"C","m":19.7},{"name":"D","m":20.3},...
```

then the winner, and a **close** frame (opcode 8, with status 1000: normal). On the page, a few lines of JavaScript
open the socket (`new WebSocket("ws://.../live")`) and redraw a bar per rider for each message. That's the picture
at the top of this page.

`std.http.Server` can do the upgrade and frames for you (`request.respondWebSocket`). Now you know what it does.

::: tip Try it
Open the board's page and watch a race. Then open the browser's developer tools, Network, click `live`: the
**Messages** tab shows every frame. Try `/live?seed=7` twice from the tools' console
(`new WebSocket("ws://" + location.host + "/live?seed=7")`): the same race.
:::

## In the game

`src/board/ws.zig`: the handshake key, frame headers, writing and reading:

<<< @/code/steps/59-websocket/src/board/ws.zig#handshake

<<< @/code/steps/59-websocket/src/board/ws.zig#frame-header

<<< @/code/steps/59-websocket/src/board/ws.zig#read

and in `web.zig`, the `/live` route: the 101 written by hand, then the race:

<<< @/code/steps/59-websocket/src/board/web.zig#live

The game's files (`board/ws.zig` is new; `web.zig` changed):

::: code-group
<<< @/code/steps/59-websocket/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/59-websocket/src/board/web.zig [board/web.zig]
<<< @/code/steps/59-websocket/src/board/main.zig [board/main.zig]
<<< @/code/steps/59-websocket/src/board/http.zig [board/http.zig]
<<< @/code/steps/59-websocket/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/59-websocket/build.zig [build.zig]
<<< @/code/steps/59-websocket/src/main.zig [main.zig]
<<< @/code/steps/59-websocket/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/59-websocket/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/59-websocket/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/59-websocket/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/59-websocket/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/59-websocket/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/59-websocket/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/59-websocket/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/59-websocket/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/59-websocket/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/59-websocket/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/59-websocket/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/59-websocket/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/59-websocket/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/59-websocket/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/59-websocket/src/stats.zig [stats.zig]
<<< @/code/steps/59-websocket/src/loop.zig [loop.zig]
<<< @/code/steps/59-websocket/src/keys.zig [keys.zig]
<<< @/code/steps/59-websocket/src/terminal.zig [terminal.zig]
<<< @/code/steps/59-websocket/src/screen.zig [screen.zig]
<<< @/code/steps/59-websocket/src/road.zig [road.zig]
<<< @/code/steps/59-websocket/src/input.zig [input.zig]
<<< @/code/steps/59-websocket/src/c/c.h [c/c.h]
<<< @/code/steps/59-websocket/src/c/pace.h [c/pace.h]
<<< @/code/steps/59-websocket/src/c/pace.c [c/pace.c]
<<< @/code/steps/59-websocket/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/59-websocket.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/networking/59-websocket) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
