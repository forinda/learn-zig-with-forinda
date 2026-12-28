---
title: "How networks work"
description: "The OSI and TCP/IP layers, IP addresses and subnets, ports, routing, NAT and the TCP handshake, with an IPv4 header decoded by hand."
group: "Networking"
order: 1
step: 55-ip-and-subnets
---

# How networks work

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

The rest of this part writes servers: a socket, `accept`, bytes in and out. That's the top of a tall stack, and
the stack is worth knowing before you build on it. When a connection is "refused" in one case and "times out" in
another, when a server works on your laptop and nobody else can reach it, when a message arrives in pieces, the
reason is somewhere down the stack. This page is the map: the layers, how a message travels them, the addresses
that steer it, and one real packet header, read byte by byte.

<img class="lesson-art" src="/art/agama-network.svg" alt="Agama, the course's lizard, with a laptop and lines connecting it to other computers" width="400" height="300" />

## Layers

Networking is split into **layers**. Each one does one job, uses the layer below, and serves the layer above,
without needing to know how either works. Two models describe them: the **OSI model**, seven layers, used to *talk
about* networks, and the **TCP/IP model**, four layers, which is what the internet actually runs.

| OSI layer | Its job | Examples | TCP/IP layer |
|---|---|---|---|
| 7 Application | what the programs say to each other | HTTP, WebSocket, the board's line protocol, DNS | Application |
| 6 Presentation | how data is encoded | JSON, UTF-8, TLS encryption | Application |
| 5 Session | conversations that last | a WebSocket session, login state | Application |
| 4 Transport | from one *program* to another: ports, reliability | **TCP**, **UDP** | Transport |
| 3 Network | from one *computer* to another, across networks | **IP** (IPv4, IPv6), ICMP (ping) | Internet |
| 2 Data link | from one computer to the next on the same network | Ethernet, Wi-Fi, MAC addresses | Link |
| 1 Physical | bits as signals | copper, fibre, radio | Link |

The three top OSI layers blur together in practice (TCP/IP calls them all "application"), and nobody minds. The
useful idea is the boundaries, and the important one for a programmer is between 7 and 4. Your program speaks the
application protocol. The **operating system** does TCP and IP. The network card and its driver do the link. A
**socket** is the door between your program and the operating system's transport layer: `listen`, `accept`, `read`,
`write` are the whole interface.

## Encapsulation: a message on its way down

When the board's web page asks for `/live`, the request goes down the layers on the browser's computer, each
wrapping it in a header of its own, and comes back up on the board's, each layer unwrapping its own header:

```text
Application   GET /live HTTP/1.1 ...                                     the request (text)
Transport     [TCP: port 52114 -> 8080, seq, ack, flags][the request]    a segment
Network       [IP: 192.168.1.20 -> 192.168.1.28, TTL 64, protocol 6][segment]    a packet
Link          [Ethernet: MAC -> MAC][packet][checksum]                   a frame
Physical      0110100001...                                              signals
```

Each header holds what *its* layer needs and nothing more. IP doesn't know there's HTTP inside; TCP doesn't know
which Wi-Fi network it's on. That's why the board, written against sockets, works unchanged over Wi-Fi, a cable, or
to itself on one computer.

## IP addresses are 32-bit numbers

An IPv4 address like `192.168.1.37` is four bytes written in decimal: one **32-bit number**. Programs treat it as
the number; the dots are for people:

```zig
pub fn parseIp4(text: []const u8) error{BadAddress}!u32 {
    var address: u32 = 0;
    var parts = std.mem.splitScalar(u8, text, '.');
    for (0..4) |_| {
        const part = parts.next() orelse return error.BadAddress;
        if (part.len == 0 or part.len > 3) return error.BadAddress;
        const byte = std.fmt.parseInt(u8, part, 10) catch return error.BadAddress; // 256 doesn't fit a u8
        address = (address << 8) | byte;
    }
    if (parts.next() != null) return error.BadAddress;
    return address;
}
```

`192.168.1.37` is `0xC0A80125`. There are 2³² IPv4 addresses, about 4.3 billion: fewer than there are devices, which
is why private addresses and NAT exist (below), and why **IPv6** (128-bit addresses, written `2001:db8::1`) exists.
`std.Io.net.IpAddress` handles both. This page sticks to IPv4, where the numbers are small enough to see.

## Subnets and CIDR

Addresses are handed out in blocks. A **subnet** is a block: every address that starts with the same bits. **CIDR**
notation says how many bits: `192.168.1.37/24` means the first 24 bits (`192.168.1`) name the network and the last
8 name the computer on it. The **mask** is those 24 bits as ones:

```zig
pub fn mask(net: Subnet) u32 {
    if (net.prefix == 0) return 0; // shifting a u32 by 32 isn't allowed: a /0 is its own case
    return ~@as(u32, 0) << @intCast(32 - @as(u32, net.prefix));
}
```

and everything else is bitwise operations with it:

| | How | /24 example |
|---|---|---|
| network address | `address & mask` (host bits zero) | `192.168.1.0` |
| broadcast address | `network \| ~mask` (host bits one) | `192.168.1.255` |
| hosts | everything between | `.1` to `.254`, 254 of them |
| on this network? | `other & mask == network` | `192.168.1.200` yes, `192.168.2.1` no |

The step's program, `netinfo`, prints all of it:

```text
$ zig build netinfo -- 192.168.1.37/24
address    192.168.1.37 (private (192.168.0.0/16))
mask       255.255.255.0 (/24)
network    192.168.1.0
broadcast  192.168.1.255
hosts      192.168.1.1 - 192.168.1.254 (254)

$ zig build netinfo -- 10.20.30.40/20
address    10.20.30.40 (private (10.0.0.0/8))
mask       255.255.240.0 (/20)
network    10.20.16.0
broadcast  10.20.31.255
hosts      10.20.16.1 - 10.20.31.254 (4094)
```

A `/20` isn't a whole number of bytes, which is exactly where bit operations earn their keep: `10.20.30.40` and
`10.20.16.1` are on the same network, and you can't see it from the decimal.

## Why the subnet matters: routing

Every time your computer sends a packet, it asks one question: **is the destination on my subnet?**

- **Yes:** send it straight there, on the local network. The computer finds the destination's hardware (MAC)
  address with **ARP** ("who has 192.168.1.20?") and sends an Ethernet or Wi-Fi frame to it.
- **No:** send it to the **gateway**, the router, which asks the same question with its own table, and passes it on.
  Each router on the way takes one off the packet's **TTL** (time to live), and drops it at zero, so a packet in a
  loop dies instead of circling forever. `traceroute` lists those routers, one per TTL.

On one laptop, `ip addr` (Linux; `ipconfig` on Windows, `ifconfig` on macOS) says:

```text
inet 127.0.0.1/8 scope host lo
inet 192.168.1.28/24 brd 192.168.1.255 scope global dynamic noprefixroute wlp10s0
```

The Wi-Fi is on `192.168.1.0/24`: anything at `192.168.1.x` is reached directly, everything else through the router.

## Special addresses

| Range | Means |
|---|---|
| `127.0.0.0/8` | **loopback**: this computer. Packets never leave it. |
| `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` | **private**: for local networks; never routed on the internet |
| `169.254.0.0/16` | **link-local**: what a computer gives itself when nothing hands it an address |
| `0.0.0.0` | for a server, "listen on every address this computer has" |

Your home network is private, behind a router doing **NAT** (network address translation). Outgoing, it swaps your
private address for its one public address, and swaps it back for the replies. That's why a server on your laptop is
reachable from your Wi-Fi but not from the internet: nothing outside can start a connection to a private address.

And it's why the board listens on `127.0.0.1` by default. Bound to loopback, only programs on the same computer can
reach it. Bound to `0.0.0.0`, anyone on your network can, which is a decision to make on purpose.

## Ports: which program

IP gets a packet to a computer; a **port** (16 bits, 1 to 65535) gets it to a program. A TCP connection is
identified by **four numbers**: both addresses and both ports. `ss -tln` and `ss -tn` (or `netstat`) list them. With
the board running and `nc` connected to it (columns trimmed):

```text
State    Local Address:Port    Peer Address:Port
LISTEN   127.0.0.1:7177        0.0.0.0:*
ESTAB    127.0.0.1:7177        127.0.0.1:58582
ESTAB    127.0.0.1:58582       127.0.0.1:7177
```

The server **listens** on its port. Each client gets a temporary **ephemeral port** (58582 here) from the system, so
many clients can talk to one server port at once: every connection's four numbers differ.

## TCP and UDP

The two transports make different promises:

| | TCP | UDP |
|---|---|---|
| connection | yes: set up with a handshake | no: each packet stands alone |
| delivery | every byte, in order, or an error | maybe; maybe out of order; maybe twice |
| shape | a stream of bytes (you frame it) | messages (datagrams), each kept whole |
| used for | the web, files, the board | DNS, games, video calls, where late is as bad as lost |

A TCP connection starts with the **three-way handshake**: the client sends SYN ("let's talk, I'll number my bytes
from x"), the server answers SYN-ACK ("fine, I'll start from y"), the client sends ACK. Then data, each side
acknowledging what it got and resending what wasn't acknowledged. It ends with FIN from each side. Two failures
you'll meet, and what they tell you:

- **"Connection refused"**: the computer answered, but nothing listens on that port (it sent back a reset). Wrong
  port, or the server isn't running.
- **A timeout**: nothing answered at all. Wrong address, a firewall dropping packets, or the server's computer is
  unreachable.

## One real packet

Here are the first 20 bytes of a real IPv4 packet (the worked example from Wikipedia's page on the IPv4 checksum):

```text
45 00 00 73 00 00 40 00 40 11 b8 61 c0 a8 00 01 c0 a8 00 c7
```

Every field is at a fixed place, numbers big-endian, and some fields are only half a byte:

```zig
const header: Header = .{
    .version = @intCast(bytes[0] >> 4),           // high 4 bits of 0x45: version 4
    .header_bytes = (bytes[0] & 0x0f) * 4,        // low 4 bits: 5 words of 4 bytes, 20
    .total_length = std.mem.readInt(u16, bytes[2..4], .big),   // 0x0073: 115 bytes
    .ttl = bytes[8],                              // 0x40: 64 hops left
    .protocol = @enumFromInt(bytes[9]),           // 0x11: 17, UDP
    .source = std.mem.readInt(u32, bytes[12..16], .big),       // c0 a8 00 01: 192.168.0.1
    .destination = std.mem.readInt(u32, bytes[16..20], .big),  // c0 a8 00 c7: 192.168.0.199
};
```

Bytes 10 and 11 (`b8 61`) are a **checksum**: the header's 16-bit words added up, the carries folded back in, every
bit flipped. Add up a header *including* its checksum and a correct one gives zero. A router that changes the TTL
must fix the checksum too; one that didn't would leave a header that fails:

```zig
pub fn checksum(bytes: []const u8) u16 {
    var sum: u32 = 0;
    var i: usize = 0;
    while (i + 1 < bytes.len) : (i += 2) sum += std.mem.readInt(u16, bytes[i..][0..2], .big);
    if (i < bytes.len) sum += @as(u32, bytes[i]) << 8; // an odd byte at the end
    while (sum >> 16 != 0) sum = (sum & 0xffff) + (sum >> 16); // carries go back in at the bottom
    return ~@as(u16, @intCast(sum));
}
```

That's the same reading you did for the binary file in [Part 8](/guide/file-io/45-binary-files), and the same as
WebSocket frames at the end of this part: fixed offsets, byte order, bit fields, and a check before you trust it.

## Why program at these levels

Most code never touches a packet. But knowing the layers changes what you can do, and programming at them is where
a systems language like Zig is used most:

| Knowing this | Lets you |
|---|---|
| framing over a byte stream | write protocols that work over real networks, not just in tests |
| addresses, subnets, NAT | decide who can reach a server, and know why they can't |
| refused vs timed out | debug a connection from its symptom |
| headers, byte order, checksums | parse packets and file formats safely, reject what's malformed |
| what the kernel does for you | know what's cheap (a write to a socket) and what isn't (a round trip) |

Programs that work at these levels are everywhere: web servers and proxies, databases and their replication, game
servers, VPNs and firewalls, packet capture (Wireshark, tcpdump), embedded devices with their own network stacks, and
load balancers that read headers millions of times a second. They're written in languages that let you control
memory and bytes exactly: C, Rust, and Zig. TigerBeetle, a database written in Zig, has its own network protocol, and
Bun, a JavaScript runtime written largely in Zig, its own servers.

::: tip Try it
Find your own address and prefix (`ip addr`, `ipconfig` or `ifconfig`), and run `zig build netinfo -- <it>`: how
many computers can your network hold? Then try `ping 127.0.0.1` and `traceroute 8.8.8.8` (`tracert` on Windows) to
see the routers between you and a public address.
:::

## In the game

The game doesn't use the network yet: that starts on the next page. This step adds the network's arithmetic, in a
module of its own (`src/net/ip.zig`, imported as `net`), and the `netinfo` program:

<<< @/code/steps/55-ip-and-subnets/src/net/ip.zig#subnet

the header:

<<< @/code/steps/55-ip-and-subnets/src/net/ip.zig#header

and the program, with `{f}` printing addresses through `Dotted.format`:

<<< @/code/steps/55-ip-and-subnets/src/netinfo.zig#main

The game's files (`src/net/ip.zig` and `src/netinfo.zig` are new):

::: code-group
<<< @/code/steps/55-ip-and-subnets/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/55-ip-and-subnets/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/55-ip-and-subnets/build.zig [build.zig]
<<< @/code/steps/55-ip-and-subnets/src/main.zig [main.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/55-ip-and-subnets/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/55-ip-and-subnets/src/stats.zig [stats.zig]
<<< @/code/steps/55-ip-and-subnets/src/loop.zig [loop.zig]
<<< @/code/steps/55-ip-and-subnets/src/keys.zig [keys.zig]
<<< @/code/steps/55-ip-and-subnets/src/terminal.zig [terminal.zig]
<<< @/code/steps/55-ip-and-subnets/src/screen.zig [screen.zig]
<<< @/code/steps/55-ip-and-subnets/src/road.zig [road.zig]
<<< @/code/steps/55-ip-and-subnets/src/input.zig [input.zig]
<<< @/code/steps/55-ip-and-subnets/src/c/c.h [c/c.h]
<<< @/code/steps/55-ip-and-subnets/src/c/pace.h [c/pace.h]
<<< @/code/steps/55-ip-and-subnets/src/c/pace.c [c/pace.c]
<<< @/code/steps/55-ip-and-subnets/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/55-ip-and-subnets.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/networking/55-how-networks-work) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
