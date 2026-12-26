---
title: "WebSocket"
description: "Check your understanding of the upgrade, the accept key, frame headers as packed structs, lengths, masking and refusals."
group: "Networking"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 59-websocket
competency: "I can read and write a binary protocol: byte order, bit fields and framing"
---

# WebSocket

**Read first:** [WebSocket](/guide/networking/59-websocket) in the Guide. This lesson checks you understood it.

## Recall

::: quiz What does Sec-WebSocket-Accept prove?
- [ ] That the connection is encrypted
- [x] That the server read the request and speaks WebSocket: it's SHA-1 of the client's key and a fixed GUID, in base64
- [ ] The client's identity
- [ ] That the server has a certificate

A plain HTTP server or a cache couldn't produce it by accident.
:::

::: quiz Why must a server refuse an unmasked frame from a client?
- [ ] Unmasked frames are encrypted differently
- [x] The protocol requires clients to mask; accepting unmasked frames would allow what masking exists to prevent (bytes crafted to fool proxies)
- [ ] It can't read them
- [ ] Unmasked frames are always too long

Masking isn't secrecy (the key is in the frame); it's a rule the server enforces.
:::

::: quiz A packed struct(u8) { opcode: u4, reserved: u3, fin: bool } is @bitCast from 0x81. What is it?
- [ ] fin false, opcode 8
- [x] fin true, opcode 1 (text)
- [ ] fin true, opcode 8
- [ ] fin false, opcode 1

The first field is the lowest bits: opcode is 0x1, fin is bit 7 (0x80).
:::

## Predict

```zig
try writeFrame(&w, .text, &(@as([300]u8, @splat('x'))));
// the first four bytes of w.buffered()?
```

::: quiz What are they?
- [ ] 81 2C 01 00
- [x] 81 7E 01 2C
- [ ] 81 FF 01 2C
- [ ] 01 81 2C 01

300 doesn't fit in 7 bits: 126 (0x7E), then 300 as a big-endian u16: 01 2C.
:::

## Fix it

`writeFrame`'s middle case:

```zig
try w.writeByte(@bitCast(Byte1{ .len = 126, .masked = false }));
try w.writeInt(u16, @intCast(payload.len), .little);
```

```text
error: 'ws.test.a frame's length takes 1, 3 or 9 bytes, by how long the payload is' failed:
       slices differ. first difference occurs at index 2 (0x2)
       ============ expected this output: =============  len: 4 (0x4)
       81 7E 01 2C
```

::: quiz What's wrong?
- [ ] 126 should be 127
- [x] Network byte order is big-endian: .little writes 2C 01, which a browser reads as 11265 bytes
- [ ] The length must include the header
- [ ] u16 should be u32

A browser would wait for 11 265 bytes that never come. Byte order is part of the protocol, not a detail.
:::

## Build it

### Exercise

Ping and pong: every 5 seconds of a live race, the server sends a **ping** frame (opcode 9, a short payload); a
browser answers each with a **pong** (opcode 10) carrying the same payload. Read the client's frames in a task of
their own while the race streams (a `Group` or `io.concurrent`), and end the race early if a pong doesn't come within
10 seconds. Tests first: a test client that answers pings keeps the race going; one that doesn't is dropped.

```sh
zig build test --summary all
```

## Stretch

Let the browser choose the race: a seed box and a Start button on the page, opening `/live?seed=N`; and a
`?speed=` from 1 to 20 (refuse others with a 400). The page shows the seed of the race it's watching, so a good race
can be shared by its address.
