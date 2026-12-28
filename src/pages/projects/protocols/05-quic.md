---
title: "QUIC streams"
description: "Variable-length integers checked against RFC 9000's own table, reassembly per stream with offsets, and the same lost frame as HTTP/2 costing half as much."
group: "Protocols from scratch"
order: 5
step: 05-quic
---

# QUIC streams

[The last step](/projects/protocols/04-http2) ended on a number it could not improve. Eight frames, two streams,
one lost: four frames that had arrived sat undeliverable, and two of them belonged to the stream that lost
nothing.

That is TCP's doing, not HTTP/2's. TCP hands over bytes in the order they were sent and will not skip a gap, so
every stream sharing the connection shares the gap too. The only way out is not to use TCP.

::: warning What this step does not build
QUIC folds the TLS handshake into its transport, so a real implementation redoes [step 2](/projects/protocols/02-tls)
inside the packet layer — connection IDs, packet number spaces, separate keys per space. That is a large piece of
work and this step does not attempt it.

What it builds is the part that makes QUIC worth the trouble: reassembly per stream. The handshake is described
below and not implemented.
:::

## Numbers that fit

QUIC counts things that are usually small and occasionally enormous — stream ids, offsets, frame lengths. A
fixed width is either wasteful or too small, so the top two bits of the first byte say how many bytes the number
occupies:

(Packet numbers in a packet header are **not** encoded this way. RFC 9000 §17.1 gives them their own one-to-four
byte form, because the header is protected differently. Reaching for this encoder there would be a mistake.)

<<< @/code/projects/net/steps/05-quic/src/quic.zig#varint

```
$ zig build run
QUIC's integers are as long as they need to be:
                   37  1 byte(s)  25
                15293  2 byte(s)  7bbd
            494878333  4 byte(s)  9d7f3e7d
   151288809941952652  8 byte(s)  c2197c5eff14e88c
```

Those four numbers and those four encodings are **RFC 9000's own table**, and the bytes match it exactly. That is
a real check against the specification rather than against another implementation — which is worth saying, because
[step 2](/projects/protocols/02-tls) could not get one and says so.

## Offsets, not order

Here is the whole difference. A TCP segment says "the next bytes". A QUIC frame says **where in its stream the
bytes go**:

<<< @/code/projects/net/steps/05-quic/src/quic.zig#stream

A receiver can put a frame in place without needing what came before it, because the frame says where it belongs.
Bytes behind a gap are held — handing them over would give the reader the middle of a stream as though it were the
start — but they are held **in their own stream**, and no other stream knows or cares:

```
$ zig build run
bytes 8 to 15 arrive first; readable so far: ""
then 0 to 7 arrives and both come at once: "0123456789abcdef"
```

A gap is the **sender's** to create, though, and that is worth stopping on. The sender picks the offsets, so
without a bound it decides how much memory the receiver spends holding bytes that nobody can read yet: frames at
offsets a hundred, two hundred, three hundred, none of them ever readable, all of them kept. `limit` is the
answer, and it is step 4's per-stream window again, for the same reason and at the same granularity — per
stream, so a sender filling its own buffer does not take the others' room.

This one was not in the review of the first draft; it turned up reading the finished code back. The step before it
has a window, this one had dropped the idea, and the page claiming streams are independent would have been
describing code where one stream could exhaust the process.

**And the first version of that bound was still wrong**, which is the more useful half of the story. It counted
payload bytes. A frame carrying *nothing at all*, at an offset that leaves a gap, costs zero payload and still
takes a slot in the list — so a sender that sends empty frames forever is bounded by nothing. Against a 256-byte
limit the test accepted 2,475 of them.

The repair is `piece_overhead`, 32 bytes charged for tracking a piece whatever it carries. If that number looks
familiar it is because [HPACK's table](/projects/protocols/04-http2) charges 32 bytes an entry for exactly this
reason, one step earlier, and this page's author wrote that comment and then made the same mistake anyway. A cap
that counts the payload and not the bookkeeping is the normal way to get this wrong twice.

The check is also a subtraction rather than an addition — `cost > limit - held`, not `held + cost > limit` —
because adding first is how a cap gets overflowed by the very number it exists to bound. That is [step 4's frame
length](/projects/protocols/04-http2) again, in a different costume.

Two other cases matter as much and are easy to get wrong. A retransmitted frame may **overlap** what is already in
place, because the sender did not know how much arrived — so an overlap is trimmed, not refused. And a frame
entirely behind what has been read is a plain duplicate, which costs nothing. A receiver that errored on either
would break on an ordinary, correct sender.

## The same loss, counted again

```
$ zig build run
the same eight frames, the same loss, counted the same way:
  over one ordered connection:  4 frames waiting, across 2 streams
  over per-stream reassembly:   2 frames waiting, across 1 stream
  the stream that lost nothing now waits for nothing
```

Both numbers come from the same eight frames with the same frame lost, but they are not measured the same way,
and saying so matters. The TCP figure comes from the ordering model: `headOfLine` counts the frames after the
lost one, because a single ordered stream has no per-stream buffers to inspect. The QUIC figure is a real
measurement — `delayed_frames` is how many pieces are sitting in `waiting` when delivery finishes.

Half the delay, and the half that remains is in the stream that actually lost something. The other stream is
untouched. That is the entire reason QUIC exists, and it is why HTTP/3 is HTTP/2's semantics over this instead of
over TCP.

## What the handshake does, and why it is not here

QUIC runs on UDP, which offers no connection, no ordering and no security. So QUIC provides all three itself, and
folds TLS in rather than layering it on:

- The TLS handshake messages travel in QUIC's own crypto frames, not in TLS records.
- Keys are derived per **packet number space**, so initial, handshake and application packets are protected
  separately.
- The packet header is protected too, not just the payload, which makes a connection far harder to follow or
  interfere with from the middle of the network.
- A connection is named by a **connection ID** rather than by addresses, so it survives a change of network — this
  is why a QUIC download continues when a phone moves from wifi to cellular, and an HTTP/2 one does not.

Each of those is a step in itself. The page says what they do so the shape is clear; the code does not pretend to
implement them.

## In the project

`src/quic.zig` is the varints, the reassembly and the comparison:

<<< @/code/projects/net/steps/05-quic/src/main.zig#reassembly

<<< @/code/projects/net/steps/05-quic/src/main.zig#comparison

The project's files:

::: code-group
<<< @/code/projects/net/steps/05-quic/src/quic.zig [quic.zig]
<<< @/code/projects/net/steps/05-quic/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/protocols/05-quic) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
