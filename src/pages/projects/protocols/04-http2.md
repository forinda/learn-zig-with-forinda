---
title: "HTTP/2"
description: "Nine bytes in front of every frame, many streams on one connection, a window per stream, HPACK's two tables, and the one delay HTTP/2 could not remove."
group: "Protocols from scratch"
order: 4
step: 04-http2
---

# HTTP/2

[Part 11](/guide/networking/58-http) built HTTP/1.1: a request as lines of text, a reply after it, one at a time
down the connection. That last part is the problem. A page needs a hundred things, and a connection carries one
request at a time, so a browser opened six connections and queued the rest.

HTTP/2 keeps every header and status code and changes the shape underneath: one connection, many numbered
**streams**, interleaved frame by frame.

## Frames

Nine bytes in front of everything: three of length, one of kind, one of flags, four of stream.

<<< @/code/projects/net/steps/04-http2/src/h2.zig#frames

Two requests and a reply, on one connection:

```
$ zig build run
two requests and a reply, interleaved on one connection: 52 bytes
  stream  1  headers    5 bytes  GET /
  stream  3  headers   14 bytes  GET /style.css
  stream  1  data       6 bytes  <html>
```

Stream 1 and stream 3, their frames mixed together, each reassembled by its number. Odd numbers are the client's;
the server uses even ones, so neither can pick the same id as the other.

One detail in `readFrame` is not stylistic. The length is three bytes a sender chooses, and the largest value
they can write is `0xffffff`. Adding the nine-byte header to that **does not fit in a three-byte integer** — so
reading the length into its own narrow type and then adding gives a sender a way to crash the program with a
frame header and no payload at all. A security review of the first version of this file found exactly that, and
the test is the proof:

```
thread panic: integer overflow
    if (bytes.len < header_len + length) return error.Incomplete;
```

Nine bytes from a peer, and the process is gone. The repair is to widen before adding, which makes the width of
the arithmetic the check. This is the ordinary shape of a parser bug: not the elaborate case you were watching
for, but the largest ordinary value, in the one place where the attacker picks the number.

Note what `readFrame` does with the top bit of the stream id. It is reserved, a sender must leave it clear, and a
receiver must read the id **as though it were not there** — so the code masks rather than rejecting. Protocols
are full of this: rules about what to send are strict, and rules about what to accept are forgiving, because the
alternative is a connection that breaks when the other end has a bug.

## A window each

Many streams on one connection raises a question HTTP/1.1 never had to answer: what stops a large download
filling the connection and starving everything else?

A window per stream:

<<< @/code/projects/net/steps/04-http2/src/h2.zig#streams

A stream may send up to its window and then must wait for the receiver to say it has read some.

HTTP/2 actually keeps **both**: a window for the whole connection and one for each stream, each starting at
65,535 bytes, with a DATA frame spending credit from both (RFC 9113 §5.2.1 and §6.9.1). The connection window
caps the total in flight; the per-stream window is what stops a single large download consuming all of it and
returning us to HTTP/1.1's problem by another route. The code here models only the per-stream half, which is the
half this step is about — but it is a simplification, not the whole rule.

## Headers as numbers

HTTP headers repeat. Every request on a connection sends much the same set, and HTTP/1.1 sent each of them again
in full as text. HPACK replaces a header with an index into a table both ends keep:

<<< @/code/projects/net/steps/04-http2/src/hpack.zig#table

```
$ zig build run
index 2 is :method GET and index 7 is :scheme https: 2 bytes where the text is 22
  a header this connection added is index 62: x-trace abc123
```

Indices 1 to 61 are fixed — the same table in every HTTP/2 implementation. From 62 up, they are what this
connection has added, newest first, which means **a dynamic entry's index changes as more arrive**.

That shared numbering is why `get` refuses an index it does not have rather than inventing an entry. Both ends
keep their own copy of this table, built from the same stream of insertions. A receiver that guesses at one bad
index does not decode one header wrongly — it decodes every header after it wrongly, because the tables have
drifted apart and nothing says so.

There is a subtler one in `insert`, also from the review. HPACK's commonest insertion names a header the table
already holds and gives it a new value — so the name handed to `insert` often **points into the table's own
storage**, at the entry the insertion is about to evict. The first version evicted before copying, and the test
catches it exactly:

```
expected: x-trace
   found: UUUUUUU
```

That is freed memory read straight back into the table, under a name that looks almost right. Copy first, evict
second.

The 32 bytes added to each entry's cost are the specification's, not an implementation detail: without them a
table could be filled with empty headers for free.

## The delay it could not remove

HTTP/2 fixed the queue at the protocol level. Underneath, every stream still shares one TCP connection, and TCP
delivers bytes in the order they were sent and will not skip a gap:

```
$ zig build run
eight frames down one connection, two streams, one frame lost:
  4 frames arrived and waited, across 2 streams
  the other stream lost nothing and still waited: that is head-of-line blocking
```

One frame goes missing and four frames that **did arrive** sit in the receiver's buffer, undeliverable, because
something in front of them has not come. Two of them belong to the other stream. That stream lost nothing. It is
waiting on a packet from a conversation it has no part in.

This is **head-of-line blocking**, and it cannot be fixed in HTTP/2, because it is not HTTP/2's doing. Six
separate HTTP/1.1 connections did not have this problem: a loss on one did not touch the other five. Multiplexing
onto one connection bought smaller headers and no queue, and paid for it by making every stream share one
ordered byte stream.

Fixing it means not using TCP, which is what the [next step](/projects/protocols/05-quic) is about.

::: tip Try it
Change `lost` from 3 to 0 and to 7 and see how the count moves. A loss at the start delays everything; a loss at
the end delays nothing. That asymmetry is why a lost packet early in a connection hurts far more than a late one.
:::

## In the project

`src/h2.zig` is the framing and the streams, `src/hpack.zig` the tables:

<<< @/code/projects/net/steps/04-http2/src/main.zig#frames

<<< @/code/projects/net/steps/04-http2/src/main.zig#headofline

The project's files:

::: code-group
<<< @/code/projects/net/steps/04-http2/src/h2.zig [h2.zig]
<<< @/code/projects/net/steps/04-http2/src/hpack.zig [hpack.zig]
<<< @/code/projects/net/steps/04-http2/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/protocols/04-http2) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
