---
title: "Networking, end to end"
description: "Fourteen steps on one subject: sockets, many clients, HTTP, WebSocket and Socket.IO, then DNS, TLS 1.3, congestion control, HTTP/2 and QUIC written from their specifications."
sidebar: "false"
---

# Networking, end to end

Networking on this site is fourteen steps in two halves, and they answer different questions.

The first nine are in [the Guide](/guide/networking/55-how-networks-work), where they belong: they are part of one
cumulative program, each step adding to the one before, ending in a live site serving a race in a browser. They
teach **how to use a network** — open a connection, serve many clients, speak HTTP, frame a WebSocket message.

The five here are their own program, and they ask a different question: **why does the protocol look like that?**
Each one is read off the wire and written from its specification, with the reasoning and the measurements kept.

## The nine: using a network

Follow these in order; each builds on the last.

| Step | What it builds |
| --- | --- |
| [55. How networks work](/guide/networking/55-how-networks-work) | A packet's journey: layers, addresses, subnets and ports, by hand |
| [56. TCP sockets](/guide/networking/56-tcp-sockets) | A client and a server that talk to each other |
| [57. Many clients](/guide/networking/57-many-clients) | One server, many connections at once, with `std.Io` |
| [58. HTTP](/guide/networking/58-http) | HTTP by hand, then with `std.http` |
| [59. WebSocket](/guide/networking/59-websocket) | Frames bit by bit: masking, opcodes, continuation |
| [60. Engine.IO](/guide/socket-io/60-engine-io) | The transport under Socket.IO, polling and upgrade |
| [61. Socket.IO packets](/guide/socket-io/61-socket-io-packets) | The packet grammar, parsed and fuzzed |
| [62. Rooms and broadcasting](/guide/socket-io/62-rooms-and-broadcasting) | Many clients, grouped, each hearing what it should |
| [63. A live site](/guide/socket-io/63-a-live-site) | A web server of your own, serving the race live |

## The five: why the protocol is shaped that way

These stand on their own and can be read in any order, though they are written to be read as a sequence — the last
two are a question and its answer.

| Step | What it builds | What it answers |
| --- | --- | --- |
| [1. A resolver](/projects/protocols/01-dns) | DNS packets, compression pointers, a cache | How does a name become an address, and what can a malicious reply do to the program that reads it? |
| [2. A handshake](/projects/protocols/02-tls) | X25519, the RFC 8446 key schedule, AEAD records | How do two ends that have never met agree on a key while being watched? |
| [3. Why TCP is shaped like that](/projects/protocols/03-congestion) | Slow start, halving on loss, a retransmission timeout | How fast should a sender send, when nobody can tell it the answer? |
| [4. HTTP/2](/projects/protocols/04-http2) | Frames, streams, per-stream windows, HPACK | How do many conversations share one connection — and what delay does that leave behind? |
| [5. QUIC streams](/projects/protocols/05-quic) | Variable-length integers, reassembly per stream | How do you remove a delay that belongs to TCP rather than to HTTP? |

## Two warnings worth reading first

**This code must never terminate real traffic.** `std.crypto.tls` ships a client and no server, so step 2's
handshake is written from the specification and read by nobody. A bug in a parser is a wrong answer; a bug in TLS
is broken confidentiality, silently. Read it to know what your library does, then use the library.

**The link in step 3 is arithmetic, not a wire.** Its loss comes from a seeded random and its clock is a counter,
because a real lossy network gives a different answer every run and none of them can be checked. What is measured
there is a sender's behaviour over a controlled link, not a journey across the internet.

## What these steps found

Each of the five carries at least one thing that only showed up because the code was written and then attacked:

- A DNS name can point at itself. Bounding the pointer hops is not enough, and neither is requiring pointers to
  go backwards — a pointer at 38 back to 33 is backwards every pass. What works is a floor plus the 255-byte cap
  the specification already sets.
- A record layer that derives two keys and then uses one of them is not protected in either direction, and a test
  asserting the keys differ will pass the whole time.
- One percent packet loss costs **4.75 times** the time of a clean link, because loss does not just cost the lost
  packet — it halves the window, and the next several round trips are spent climbing back.
- Nine bytes of HTTP/2 frame header, with the largest length a peer may legally write, crashed the program:
  `0xffffff` plus the header does not fit in the length field's own type.
- HPACK's commonest insertion names a header the table already holds, so copying after eviction reads freed
  memory back into the table under a name that looks almost right.

::: details How the five fit together, if you want the whole argument first
Steps 1 and 2 are the two things that happen before any request: a name becomes an address, and two ends agree on
a key. Step 3 is the behaviour of the link underneath both.

Steps 4 and 5 are a question and its answer. HTTP/2 puts many conversations on one connection and leaves one
delay behind; QUIC removes that delay by not using TCP. Read them in that order or the answer arrives before the
question.
:::

Start with [a resolver](/projects/protocols/01-dns), or with [how networks work](/guide/networking/55-how-networks-work)
if you have not opened a socket before.
