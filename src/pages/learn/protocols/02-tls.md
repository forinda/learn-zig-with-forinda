---
title: "TLS 1.3"
description: "Check your understanding of TLS 1.3: agreeing a key in the open, what the transcript hash is for, a key per direction, authenticated headers and the sequence number nobody sends."
group: "Protocols from scratch"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 02-tls
competency: "I can implement a network protocol from its specification"
---

# TLS 1.3

**Read first:** [TLS 1.3](/projects/protocols/02-tls) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does the transcript hash go into the key schedule?
- [ ] To prove the server's certificate is valid
- [x] So that two handshakes differing anywhere end with different keys
- [ ] To compress the handshake messages
- [ ] Because HKDF requires a salt of that length

Every byte of both hellos feeds the keys. A recording of one handshake is then useless against another, and a
message from an old conversation cannot be spliced into a new one.
:::

::: quiz The record header is sent in the clear. What stops someone changing the length in it?
- [ ] Nothing; a receiver has to trust the length
- [ ] It is encrypted with a separate header key
- [x] It is fed to the cipher as associated data, so changing it breaks the tag
- [ ] A checksum over the header follows the tag

Authenticated but not encrypted. A receiver needs the length readable to find the end of the record, and any
change to it makes the tag fail.
:::

::: quiz Why does `open` never return the bytes it decrypted when the tag does not match?
- [ ] Because the bytes are always meaningless in that case
- [ ] To save the allocation
- [x] Because an attacker who learns why a record failed can often read it a byte at a time
- [ ] Because TLS forbids decrypting before verifying

That is the padding-oracle shape. Fail or succeed, with nothing in between and no detail about which part went
wrong.
:::

## Predict

```zig
const keys = schedule(shared, transcript);
const sealed = try seal(gpa, keys, .client, 0, "attack at dawn");
const opened = open(gpa, keys, .server, 0, sealed);
```

::: quiz What is `opened`?
- [ ] "attack at dawn": the keys come from the same schedule
- [x] `error.AuthenticationFailed`
- [ ] An empty slice
- [ ] "attack at dawn", but only because the sequence matches

Each direction has its own key. The record was sealed with the client's and is being opened with the server's, so
the tag does not match — which is the whole reason the schedule derives two.
:::

## Fix it

This is the record layer as it was first written:

```zig
pub fn seal(gpa: Allocator, keys: Keys, seq: u64, plain: []const u8) ![]u8 {
    ...
    Aead.encrypt(body[0..plain.len], &tag, plain, header, nonce(keys.client_iv, seq), keys.client_key);
}

pub fn open(gpa: Allocator, keys: Keys, seq: u64, sealed: []const u8) ![]u8 {
    ...
    Aead.decrypt(out, cipher, tag, header, nonce(keys.client_iv, seq), keys.client_key) catch ...;
}
```

::: quiz What is wrong with it?
- [ ] The nonce should be random rather than derived from the sequence
- [ ] The header must be encrypted, not just authenticated
- [x] Both functions use the client's key whatever direction the record goes, so the server's key is never used
- [ ] `seq` should start at 1, not 0

The schedule derives four values and this reaches for two of them. A record the client sent would open as a
server record, which is exactly what two keys exist to prevent — and the test asserting the keys differ passes
the whole time, because it never looks at the record layer.
:::

The repair is to make the direction something the caller must state:

```zig
pub const Side = enum { client, server };

pub fn of(keys: Keys, side: Side) struct { [Aead.key_length]u8, [Aead.nonce_length]u8 } {
    return switch (side) {
        .client => .{ keys.client_key, keys.client_iv },
        .server => .{ keys.server_key, keys.server_iv },
    };
}
```

## Build it

Run the tests for this step:

```sh
cd code/projects/net/steps/02-tls
zig build test
```

Eight pass for TLS and nine for the resolver beside it. Then break the repair above on purpose: make `of` ignore
its `side` and return the client's key both times. The test `a record sealed by one side does not open as the
other's` stops erroring and hands back `attack at dawn` — the plaintext, opened with the wrong direction's key.

### Exercise

The step seals one record. Seal three in a row, at sequences 0, 1 and 2, and open them in order.

Then open them out of order, and work out from `nonce` why the second one fails. The sequence is never sent, so a
receiver that loses count cannot recover by reading the record — which is why TLS runs over a protocol that does
not lose or reorder what it carries. That protocol is the subject of the next step.

## Stretch

`seal` allocates a new buffer for every record. A connection sending thousands of small records allocates
thousands of times, and the sizes are all known in advance: header, body, tag.

Give `seal` a caller-supplied buffer instead — `seal(keys, side, seq, plain, out)` returning the slice of `out`
it filled, and an error when `out` is too small. Then measure it against the allocating version over ten thousand
records and report both numbers. If the difference is small, say so: a change that costs an argument and buys
nothing is worth knowing about too.
