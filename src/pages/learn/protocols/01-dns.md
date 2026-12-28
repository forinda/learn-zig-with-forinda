---
title: "A resolver"
description: "Check your understanding of DNS: names as labels, compression pointers and the loop they allow, counts a sender chooses, the truncation bit, and caching by time to live."
group: "Protocols from scratch"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 01-dns
competency: "I can implement a network protocol from its specification"
---

# A resolver

**Read first:** [A resolver](/projects/protocols/01-dns) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is no DNS label allowed to be longer than 63 bytes?
- [ ] Because a label is stored in a 6-bit field
- [x] Because a length byte of 192 or more marks a compression pointer instead
- [ ] Because UDP datagrams are limited to 512 bytes
- [ ] Because older servers could not allocate more

A length byte with its top two bits set is a pointer, not a length. That takes every value from 192 upward out of
use, and 63 is the largest number that still fits below the bits the pointer needs.
:::

::: quiz A reply arrives with the truncation bit set and no answers. What does it mean?
- [ ] The name does not exist
- [ ] The server is overloaded and the query should be dropped
- [x] The answer was too big for a datagram, so the query should be repeated over TCP
- [ ] The reply was corrupted in transit and should be ignored

It is neither an error nor an answer. Treating it as "no records" reports a name as unresolvable when it resolves
perfectly well over TCP.
:::

## Predict

```zig
const name = "www.example.com";
var out: std.Io.Writer.Allocating = .init(gpa);
var labels = std.mem.splitScalar(u8, name, '.');
while (labels.next()) |label| {
    try out.writer.writeByte(@intCast(label.len));
    try out.writer.writeAll(label);
}
try out.writer.writeByte(0);
```

::: quiz How many bytes does `out` hold?
- [ ] 15
- [ ] 16
- [x] 17
- [ ] 18

`3www` is 4 bytes, `7example` is 8, `3com` is 4, and the zero that ends the name is 1: 17 in all. The dots are
not sent — each label's length byte already says where it stops — so the name costs two more bytes than its text,
not fewer.
:::

## Fix it

This reads the answers a reply says it carries:

```zig
const answers = std.mem.readInt(u16, packet[6..8], .big);
var at: usize = header_len;
for (0..answers) |_| {
    const name, const next = try readName(gpa, packet, at);
    const ttl = std.mem.readInt(u32, packet[next + 4 ..][0..4], .big);
    const length = std.mem.readInt(u16, packet[next + 8 ..][0..2], .big);
    at = next + 10 + length;
}
```

::: quiz What does a hostile reply do to this loop?
- [ ] Nothing: `readName` already checks every offset it reads
- [x] A count larger than the packet makes it read past the end of the buffer
- [ ] It loops for ever on a compressed name
- [ ] It reports the wrong ttl but stays inside the packet

`answers` is two bytes the sender chose. `readName` bounds its own reads, but nothing here checks that the ten
bytes of record header after the name arrived, nor that the record's data did. A reply claiming five answers and
carrying one reads whatever follows the buffer — a panic in a safe build, and silently wrong data in a fast one.
:::

The repair is a bound before each read that a count can stretch:

```zig
if (next + 10 > packet.len) return error.Truncated;
...
if (body + length > packet.len) return error.Truncated;
```

## Build it

Run the tests for this step:

```sh
cd code/projects/net/steps/01-dns
zig build test
```

All nine pass. The pair worth looking at is `a name that points to itself is an error, not a hang` and `a label
that points back to itself is refused`. Weaken the floor in `readName` to "a pointer must go backwards from
itself" and the second one fails with `NameTooLong` instead: the loop still turned, and only the 255-byte cap
stopped it. Take the cap out as well and it runs until the packet's own bounds do, building the name all the way.

### Exercise

`fixtures.zig` has a reply whose answer name is `mail` followed by a pointer to the `example.com` in the question.
Write a fixture of your own for the case it does not cover: an answer name that is **only** a pointer, to a name
that *itself* ends in a pointer. Two hops, both legitimate.

Then check your resolver reads it, and work out from `readName` what the returned offset should be — the position
after the first pointer, or after the name it eventually found? Only one of those leaves the next record where the
parser expects it.

## Stretch

The cache keeps a list and walks it. Ten thousand names make every lookup a scan of ten thousand entries.

Swap the list for a `std.StringHashMap`, keyed by the name and the kind together, and keep the expiry behaviour
exactly as it is: a record past its time to live is not a hit. Then prove you have not changed what the cache
means — the existing test must still pass unaltered, because its subject is the lifetime, not the lookup.
