---
title: "TLS 1.3"
description: "A key agreed in the open that a watcher cannot work out, the schedule that turns it into four keys, records sealed and opened, and why this code must never carry real traffic."
group: "Protocols from scratch"
order: 2
step: 02-tls
---

# TLS 1.3

[The resolver](/projects/protocols/01-dns) found an address. Everything sent to it so far would travel in the
clear: every router on the path can read a request, and change it.

TLS fixes that, and the interesting part is not the encryption. Encryption needs a key, and the two ends have
never met. They have to agree on one **while being watched**, by a watcher who sees every byte they exchange and
can send bytes of their own.

::: warning This code must never terminate real traffic
`std.crypto.tls` ships a `Client` and no server, so there is nothing to wrap here: the handshake state machine
below is written from the specification and has been read by nobody. A TLS implementation's bugs are not wrong
answers, they are broken confidentiality, and they are found by years of attack rather than by a test suite.

The cryptography here is `std.crypto`'s and is sound. The order it is used in is mine. Read this to know what
your TLS library does; use the library.
:::

## Agreeing in the open

Both ends generate a key pair and send each other the public half. Each then combines its own secret half with the
other's public half, and both arrive at the same number:

```
client secret × server public  ─┐
                                ├─→  the same 32 bytes
server secret × client public  ─┘
```

A watcher sees both public halves and cannot get there. That is the whole trick, and it is one function call:

```zig
const shared = try std.crypto.dh.X25519.scalarmult(client.secret_key, server.public_key);
```

The step's program fixes both key pairs so its output is identical on every machine. A real handshake generates
them per connection and throws them away after, which is what keeps a conversation unreadable even to someone who
later learns the server's long-term key.

## One secret becomes four keys

The shared secret is not used as a key. It goes through a **key schedule** — a fixed sequence of derivations whose
order is in the specification and is not arbitrary:

<<< @/code/projects/net/steps/02-tls/src/tls.zig#schedule

Two things fall out of that shape.

The transcript hash goes in. Two handshakes that differ anywhere — a single byte of either hello — end with
different keys, so a recording of one is useless against the other, and a watcher cannot splice a message from an
old conversation into a new one.

And each direction gets its own key. Not one key used both ways:

```
$ zig build run
  client key:     feab22d70581e1d2d304eb75bf15aeaf
  server key:     2473cebfac245481bc7b5fd69f25aae7
```

With one key for both, a record the client sent could be played back to the client and would open correctly,
because it was sealed with the key the client is using to read. Two keys make that impossible by construction.

`hkdfExpandLabel` is `std.crypto.tls`'s own, and the schedule is tested by recomputing the whole chain against
it, stage by stage:

```zig
const early = Hkdf.extract(&.{0}, &zeros);
const derived = std.crypto.tls.hkdfExpandLabel(Hkdf, early, "derived", &sha(""), 32);
const handshake = Hkdf.extract(&derived, &shared);
const c_secret = std.crypto.tls.hkdfExpandLabel(Hkdf, handshake, "c hs traffic", &transcript, 32);
const want_ck = std.crypto.tls.hkdfExpandLabel(Hkdf, c_secret, "key", "", Aead.key_length);

const keys = schedule(shared, transcript);
try std.testing.expectEqualSlices(u8, &want_ck, &keys.client_key);
```

**The first version of this test was worthless, and the way it was worthless is worth seeing.** It called
`expandLabel` and compared it to `std.crypto.tls.hkdfExpandLabel` — but `expandLabel` *is* a one-line call to
that function, so the test compared it with itself. It never called `schedule` at all. Deleting the `"derived"
stage from the schedule would have left it passing, and this page claimed it proved the schedule correct.

The version above recomputes each stage independently and compares the result to what `schedule` produces, so
losing a stage changes the bytes and the test fails. It is still agreement with std rather than with the RFC's
own vector, which is a real limit: a mistake the two share would pass unnoticed.

::: warning These are handshake keys, not the ones a browser would use
The labels above are `c hs traffic` and `s hs traffic`: the **handshake** traffic secrets, which protect the rest
of the handshake. RFC 8446 §7.1 then derives a second pair — the application traffic secrets — from the master
secret and the transcript through the server's Finished, and those are what protect an actual HTTP request.

The example below sends a request under the handshake keys, because this step stops before Finished exists. A
real peer would reject that. It is the right shape for seeing how a record works and the wrong keys for the
traffic it carries.
:::

## A record

Once there are keys, every byte travels inside a **record**: five bytes of header, the sealed body, and a tag.

<<< @/code/projects/net/steps/02-tls/src/tls.zig#records

Three details carry their weight.

The header is authenticated but not encrypted. It has to be readable — a receiver needs the length to know where
the record ends — but it is fed to the cipher as associated data, so changing the length in flight breaks the tag.

The sequence number is never sent. Both ends count records instead. A record replayed arrives at a count that has
moved on, and its tag no longer matches:

```
$ zig build run
14 bytes of request become a 36-byte record:
  opened again:   GET / HTTP/1.1
  replayed at the next sequence: AuthenticationFailed
```

Thirty-six bytes for fourteen: five of header, sixteen of tag, and **one more that is easy to miss**. What gets
encrypted is not the content but `TLSInnerPlaintext` — the content, then a byte naming its real type, then any
padding (RFC 8446 §5.2). The visible header always says `application_data`, so the true type travels encrypted
with everything else.

The first version of this code left that byte out and produced a 35-byte record. The round trip still passed,
because `seal` and `open` were wrong in the same direction — which is the standard way a protocol implementation
convinces itself it works and then fails against anyone else.

That overhead is per record, which is why TLS sends large records rather than one per write.

And `open` either returns the message or fails. There is no third outcome. Returning what it decrypted to when the
tag did not match is how padding oracles are built: an attacker who can tell *why* a record failed can often read
it a byte at a time.

::: tip Try it
Flip one byte of the sealed record before opening it — any byte, header or body — and watch the tag catch it.
Then try sealing as `.client` and opening as `.server`.
:::

Next, what sits underneath all of this: [why TCP behaves the way it does](/projects/protocols/03-congestion).

## In the project

`src/tls.zig` is the schedule and the record layer; `main.zig` runs a handshake between two fixed key pairs:

<<< @/code/projects/net/steps/02-tls/src/main.zig#handshake

<<< @/code/projects/net/steps/02-tls/src/main.zig#record

The project's files:

::: code-group
<<< @/code/projects/net/steps/02-tls/src/tls.zig [tls.zig]
<<< @/code/projects/net/steps/02-tls/src/dns.zig [dns.zig]
<<< @/code/projects/net/steps/02-tls/src/main.zig [main.zig]
<<< @/code/projects/net/steps/02-tls/build.zig [build.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/protocols/02-tls) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
