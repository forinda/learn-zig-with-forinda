---
title: "A resolver"
description: "A DNS query built byte by byte, a reply read back, the pointers a name can hide behind, a cache that honours each record's own lifetime, and what a truncated answer asks you to do."
group: "Protocols from scratch"
order: 1
step: 01-dns
---

# A resolver

Every program that reaches the internet starts by asking a question it cannot answer itself: **where is this
name?** You type `example.com`; the machine needs `93.184.216.34`. The thing that turns one into the other is DNS,
and it is the oldest protocol most programs speak.

It is also small enough to read in an afternoon. A question is a header and a name. An answer is the same header
with records stapled to the end. There is no handshake, no negotiation, and in the common case no connection: one
datagram out, one back.

This step builds the part that reads and writes those datagrams. [Part 11](/guide/networking/55-how-networks-work)
already named DNS while taking apart an IPv4 header; this opens it.

::: tip Why not `std.Io.net.HostName.lookup`?
Zig's standard library already resolves names, and it will do it better than this code does: `HostName` has
`lookup`, pointer decompression in `expand`, and `ResolvConf` for reading `/etc/resolv.conf`. But its `DnsRecord`
knows three kinds — `A`, `CNAME` and `AAAA` — and does not give you a record's time to live, so you cannot build a
cache on it, and it does not tell you an answer was truncated, so you cannot know when to ask again over TCP. Those
three things are most of what this step is about. Use `HostName.lookup` in a program; read on to know what it does.
:::

## A name on the wire

A name is not sent as text with dots. Each label is sent as its length, then its bytes, and a zero ends the name:

```
www.example.com  →  3 w w w 7 e x a m p l e 3 c o m 0
```

Seventeen bytes for fifteen characters of name. The dots are gone, because the lengths already say where each
label stops. A length byte is at most 63, which is why no label may be longer than that — and the reason for *that*
limit is the next section.

Building a question is then the header, the name, and two numbers saying what you want to know:

<<< @/code/projects/net/steps/01-dns/src/dns.zig#build

The twelve-byte header is an id you choose, two bytes of flags, and four counts: how many questions, answers,
authority records and additional records follow. A question sets the first count to one and the rest to zero.

Run it and the name comes out exactly as above:

```
$ zig build run
asking for www.example.com, a: 33 bytes
  the name on the wire: [3]www [7]example [3]com [0]
```

Thirty-three bytes: twelve of header, seventeen of name, four for the type and class.

## The pointers a name hides behind

A reply repeats the question and then answers it, so `www.example.com` would appear twice in the same packet. DNS
has been saving those bytes since 1987: a name may end in a **pointer** to a name earlier in the same packet.

A pointer is two bytes with the top two bits set. That is why a label may not exceed 63 bytes — a length byte of
192 or more is not a length at all:

```
0xC0 0x0C  →  the name continues at offset 12
```

The answer in a real reply is usually just those two bytes. And a pointer need not replace the whole name: it can
replace the tail, so `mail.example.com` can be sent as the label `mail` followed by a pointer to the
`example.com` already in the question. Reading names means following those jumps:

<<< @/code/projects/net/steps/01-dns/src/dns.zig#names

Three details in there matter more than they look.

The first is `after`. Only the first jump moves the caller's position, because everything the pointer leads to is
somewhere else in the packet — the next record starts just past the pointer, not past the name it found.

The second is `floor`, and it took two attempts to get right. A pointer can point at another pointer, so a packet
can be written whose name points at itself:

```
offset 33:  0xC0 0x21     ← 0x21 is 33: this pointer points at itself
```

Nothing stops a sender doing that, and a resolver that follows pointers until the name ends never ends. That is
not a packet any server sends by accident, which is exactly why it has to be handled.

The obvious repair is to demand that pointers go backwards, and it is not enough. Put a label at offset 33 and a
pointer at 38 that points back to 33:

```
offset 33:  4 m a i l 0xC0 0x21
```

Every pass adds `mail` to the name, and every pass the pointer points backwards from itself. The rule is satisfied
and the loop still turns. What works is a **floor**: each jump must land strictly before anywhere the read has
already been. A packet can then only be walked towards its start, so the read runs out of packet.

The third is the length of the name itself. A DNS name may hold 255 bytes, and beyond that it is not a name
whatever the packet says. Without that cap a parser builds whatever it is sent — five labels of 63 bytes make a
320-byte name out of a packet barely larger — and with a cycle feeding it, a small packet becomes a large
allocation. The cap is what makes that finite; the floor is what makes it an error rather than a near miss:

```zig
test "a label that points back to itself is refused" {
    try std.testing.expectError(error.BadName, parse(gpa, &fixtures.label_then_pointer));
}
```

Weaken the floor to "backwards from the pointer" and that test does not pass with a different error — it comes
back `NameTooLong`, because the loop ran until the cap stopped it. The two guards catch different halves of the
same packet, which is why both are there.

## Believing the header

The counts in the header are four numbers the sender chose. A reply can say it carries five answers and carry one:

```
0x00 0x05     ← five answers, says the header
```

Read five records from a packet holding one and you walk off the end of the buffer. Zig catches that with a bounds
check in a safe build, which turns a wrong answer into a crash — better, but still not an answer. Every read that
depends on a count gets checked against what actually arrived:

<<< @/code/projects/net/steps/01-dns/src/dns.zig#parse

Three bounds in that loop, and each one catches something different: that the name fits, that the ten bytes of
record header after it fit, and that the record's own data fits. Take all three out and the test for a lying count
stops reporting an error and starts reporting a panic.

## When the answer does not fit

A DNS reply travels in a single UDP datagram, and a datagram has a size limit. When the answer is bigger — a name
with many addresses, or a signed zone — the server cannot send it. What it sends instead is a reply with no
answers and one bit set:

```
0x83 0x80     ← the 0x02 is the truncation bit
```

This is not an error, and it is not the answer. It means *ask me again over TCP*, where there is no datagram to
overflow. A resolver that treats a truncated reply as "no records" will tell you a name does not resolve when it
resolves perfectly well — which is why `truncated` is on the message rather than hidden:

```zig
test "the truncation bit is reported so the caller can use TCP" {
    try std.testing.expect(message.truncated);
    try std.testing.expectEqual(@as(usize, 0), message.answers.len);
}
```

## Keeping the answer

Every record carries a **time to live**: how many seconds it may be kept. `www.example.com` comes back with 3600,
so for the next hour there is no reason to ask again.

The cache takes the current time as an argument rather than reading the clock:

<<< @/code/projects/net/steps/01-dns/src/dns.zig#cache

That is not purity for its own sake. A cache that reads the clock can only be tested by waiting, and a test that
waits an hour is a test nobody runs. With the time passed in, the hour is three numbers:

```
$ zig build run
and once it is kept, asking again costs nothing:
  at 0 seconds: 93.184.216.34
  at 3599 seconds: 93.184.216.34
  at 3601 seconds: gone, its 3600 seconds are up — ask the server again
```

::: tip Try it
Change one byte of `fixtures.a_response` — the ttl, or a byte of the address — and run the tests. Then change the
answer count to 2 and watch which of the three bounds catches it.
:::

Next, the protocol that wraps this one in something nobody can read: TLS.

## In the project

`src/dns.zig` is the protocol and `src/fixtures.zig` the captured packets the tests read. `main.zig` asks the
question and reads the cache:

<<< @/code/projects/net/steps/01-dns/src/main.zig#question

<<< @/code/projects/net/steps/01-dns/src/main.zig#cache

The project's files:

::: code-group
<<< @/code/projects/net/steps/01-dns/src/dns.zig [dns.zig]
<<< @/code/projects/net/steps/01-dns/src/fixtures.zig [fixtures.zig]
<<< @/code/projects/net/steps/01-dns/src/main.zig [main.zig]
<<< @/code/projects/net/steps/01-dns/build.zig [build.zig]
<<< @/code/projects/net/steps/01-dns/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/protocols/01-dns) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
