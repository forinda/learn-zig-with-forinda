---
title: "HTTP/2"
description: "Check your understanding of HTTP/2: frames and stream ids, reserved bits a receiver must ignore, per-stream windows, HPACK's shared numbering, and head-of-line blocking."
group: "Protocols from scratch"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 04-http2
competency: "I can implement a network protocol from its specification"
---

# HTTP/2

**Read first:** [HTTP/2](/projects/protocols/04-http2) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is the flow-control window kept per stream rather than per connection?
- [ ] Because streams may have different priorities
- [x] Because one connection-wide limit would let a single large download starve every other stream
- [ ] Because the specification reserves the connection window for settings frames
- [ ] Because a per-connection window cannot be updated

A single limit for the whole connection returns you to HTTP/1.1's problem by another route: one download fills it
and the rest wait.
:::

::: quiz Why does `readFrame` mask the top bit of the stream id instead of rejecting a frame that sets it?
- [ ] Because the bit marks a server-initiated stream
- [ ] Because masking is faster than a comparison
- [x] Because the specification tells senders to leave it clear and receivers to read the id as though it were absent
- [ ] Because the bit is part of the length on older versions

Strict about what you send, forgiving about what you accept. The alternative is a connection that breaks whenever
the other end has a bug.
:::

::: quiz Why does `Table.get` refuse an index it has no entry for, rather than returning an empty header?
- [x] Because both ends build the table from the same insertions, so one wrong index corrupts every header after it
- [ ] Because an empty header would be sent on the wire
- [ ] Because the index might belong to the static table instead
- [ ] Because HPACK forbids empty values

The tables drift apart and nothing announces it. A guess does not cost one header, it costs the rest of the
connection.
:::

## Predict

```zig
var table: Table = .init(gpa);
try table.insert(.{ .name = "x-trace", .value = "abc" });
try table.insert(.{ .name = "x-user", .value = "7" });
const found = try table.get(63);
```

::: quiz What is `found.name`?
- [ ] "x-user"
- [x] "x-trace"
- [ ] `error.BadIndex`
- [ ] ":authority"

Dynamic entries go in at the front, so the newest is 62 and everything else shifts down. `x-trace` was 62 after
the first insert and is 63 after the second — an entry's index changes as the connection goes on.
:::

## Fix it

A receiver reading a header block:

```zig
const header = table.get(index) catch HeaderField{ .name = "", .value = "" };
try headers.append(header);
```

::: quiz What does the `catch` cost?
- [ ] One header is empty and the rest decode normally
- [ ] Nothing: an unknown index cannot occur on a valid connection
- [x] Every header after it decodes wrongly, with nothing to indicate it
- [ ] The connection closes with a protocol error

A bad index usually means the two tables have diverged. Carrying on with an empty header keeps decoding against a
table that no longer matches the sender's, and the output looks like headers the whole way — which is worse than
failing, because nothing downstream can tell.
:::

The repair is to let the error travel: a header block that cannot be decoded ends the connection, because there is
no way back to a shared table.

## Build it

Run the tests for this step:

```sh
cd code/projects/net/steps/04-http2
zig build test
```

Seven pass for the framing and streams, five for HPACK. The last framing test is the one that matters most, and it
is not about HTTP/2 at all: `one slow stream holds up the others on a single connection` measures what the next
step exists to remove.

### Exercise

`send` refuses when the window is too small, and a real sender does not give up — it waits, sends what fits, and
continues when a window update arrives.

Add that: given a payload larger than the window, send as much as fits, hold the rest, and finish it when
`update` is called. Then write the test that proves the bytes arrive in order and none are lost or repeated. The
interesting case is a payload split across three windows rather than two.

## Stretch

HPACK's dynamic table is a list, and `insert` puts entries at the front — which moves every other entry along.

The deeper question is whether that matters: the table holds at most 4,096 bytes, so a few dozen entries. Measure
before you optimise. Insert a hundred thousand headers, time it, then replace the list with a ring buffer and
time that. Report both, and if the difference is nothing, say so — that is the more useful finding, and it is the
one this table's size suggests you will get.
