---
title: "QUIC streams"
description: "Check your understanding of QUIC: variable-length integers, offsets instead of order, why overlaps are trimmed rather than refused, and what connection IDs buy."
group: "Protocols from scratch"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-quic
competency: "I can implement a network protocol from its specification"
---

# QUIC streams

**Read first:** [QUIC streams](/projects/protocols/05-quic) in Projects. This lesson checks you understood it.

## Recall

::: quiz What exactly makes QUIC's streams independent, where HTTP/2's are not?
- [ ] QUIC opens a separate UDP socket per stream
- [x] Every frame carries the offset where its bytes belong, so a receiver can place it without what came before
- [ ] QUIC retransmits lost frames faster
- [ ] Streams are reassembled by the operating system rather than the program

A TCP segment says "the next bytes", so a gap stops everything. A QUIC frame says where it goes, so only its own
stream waits.
:::

::: quiz Why is an overlapping frame trimmed rather than refused?
- [ ] Because overlaps indicate an attack and must be absorbed quietly
- [x] Because a retransmitting sender does not know how much arrived, so overlap is ordinary and correct
- [ ] Because the specification forbids refusing any frame
- [ ] Because trimming is cheaper than comparing offsets

A receiver that errored on overlap would break against a correct sender. Duplicates are the same story: behind
what is already in place, and free.
:::

::: quiz What does naming a connection by a connection ID, rather than by addresses, buy?
- [x] The connection survives a change of network, so a download continues from wifi to cellular
- [ ] It removes the need for a handshake
- [ ] It allows more streams per connection
- [ ] It makes the packet header smaller

A TCP connection is its four addresses and ports, so changing network ends it. This is the difference you feel
walking out of a building mid-download.
:::

## Predict

```zig
var stream: Stream = .init(gpa, 0);
try stream.receive(.{ .stream = 0, .offset = 4, .fin = false, .data = "4567" });
try stream.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "0123" });
const ready = stream.readable();
```

::: quiz What is `ready`?
- [ ] "4567"
- [ ] "0123"
- [x] "01234567"
- [ ] "" — the frames arrived out of order

The first frame is held because it would leave a gap. The second fills the gap and releases it in the same call,
so both become readable at once. Filling one gap can release several pieces.
:::

## Fix it

A receiver handing bytes to the application:

```zig
pub fn receive(stream: *Stream, frame: StreamFrame) !void {
    try stream.in_order.appendSlice(stream.gpa, frame.data);
}
```

::: quiz What does this do to a stream whose second frame is lost and retransmitted?
- [ ] Nothing: the bytes arrive in the end either way
- [ ] It returns an error when the retransmission arrives
- [x] It appends every frame in arrival order, so the reader gets the stream's bytes shuffled and duplicated
- [ ] It holds the frame until the gap is filled

The offset is ignored, so frame three lands where frame two belonged and the retransmission is appended again
after it. The reader is handed a stream that looks plausible and is wrong — the failure mode the offset exists to
prevent.
:::

## Build it

Run the tests for this step:

```sh
cd code/projects/net/steps/05-quic
zig build test
```

Eight pass. The one that matters most is the point of the whole track: the same eight frames and the same lost frame as step 4,
counted from the receiver's own buffers, now costing two delayed frames in one stream instead of four across two.

### Exercise

`Stream` never tells anyone the stream has ended. `StreamFrame` carries a `fin` flag and `receive` ignores it.

Make it mean something: record that the stream is finished, and have `readable` or a new `complete()` report when
every byte up to the final offset has arrived. The case worth testing is a `fin` frame that arrives **before** a
gap is filled — the sender has finished, the receiver has not, and both are correct.

## Stretch

`drain` loops over `waiting` repeatedly until nothing moves, which is O(n²) in the number of held pieces, and
`waiting` is a list a sender controls the length of.

Work out what a sender would have to do to make that expensive — how many frames, at which offsets — and then
measure it. If you can make it slow, fix it with a structure that keeps the pieces in offset order, and measure
again. If you cannot make it slow, say so and show the numbers: a bound that no sender can reach is not a bug, and
knowing which case you are in is the whole exercise.
