---
title: "How networks work"
description: "Check your understanding of the layers, encapsulation, IP addresses and subnets, routing, ports, TCP and UDP, and reading a packet header."
group: "Networking"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 55-ip-and-subnets
competency: "I can explain how a message crosses a network: layers, addresses, subnets and ports"
---

# How networks work

**Read first:** [How networks work](/guide/networking/55-how-networks-work) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz Where does a socket sit in the layers?
- [ ] Between the physical layer and the link layer
- [x] Between your program (the application layer) and the operating system's transport layer (TCP or UDP)
- [ ] Inside the network card
- [ ] Between IP and Ethernet

Your program speaks the application protocol; the OS does TCP and IP; the card and its driver do the link.
:::

::: quiz Your computer is 192.168.1.28/24. It sends a packet to 192.168.1.90, then one to 8.8.8.8. What happens?
- [ ] Both go to the router
- [ ] Both go straight to their destination
- [x] 192.168.1.90 is on the same subnet, so it goes straight there (found with ARP); 8.8.8.8 isn't, so it goes to the gateway
- [ ] 8.8.8.8 goes straight there; 192.168.1.90 goes to the router

`destination & mask == network`: on this network, deliver locally; otherwise, hand it to the router.
:::

::: quiz "Connection refused" or a timeout: which means nothing is listening on that port?
- [x] Refused: the computer answered with a reset, because no program listens there
- [ ] Timeout: the server took too long to accept
- [ ] Both mean the same
- [ ] Refused means a firewall dropped the packet

A timeout means nothing answered at all: a wrong address, a firewall, an unreachable computer.
:::

::: quiz Why can a friend on your Wi-Fi reach a server on your laptop bound to 0.0.0.0, but someone across the internet can't?
- [ ] 0.0.0.0 only accepts local addresses
- [x] Your laptop has a private address behind the router's NAT; nothing outside can start a connection to it
- [ ] The internet blocks every port above 1024
- [ ] Servers can't be reached over Wi-Fi from outside

Bound to 127.0.0.1 instead, even your friend couldn't: loopback never leaves the computer.
:::

## Predict

```zig
const net = try ip.Subnet.parse("10.20.30.40/20");
std.debug.print("{f} {f} {}\n", .{
    ip.dotted(net.network()),
    ip.dotted(net.broadcast()),
    net.contains(try ip.parseIp4("10.20.17.5")),
});
```

::: quiz What does it print?
- [ ] 10.20.30.0 10.20.30.255 false
- [x] 10.20.16.0 10.20.31.255 true
- [ ] 10.20.0.0 10.20.255.255 true
- [ ] 10.20.16.0 10.20.31.255 false

A /20 keeps the top 4 bits of the third byte: 30 is 0001 1110, so the network's third byte is 0001 0000 (16), and
16 to 31 are all in it.
:::

## Fix it

`mask`, simplified:

```zig
pub fn mask(net: Subnet) u32 {
    return ~@as(u32, 0) << @intCast(32 - @as(u32, net.prefix));
}
```

```text
error: 'ip.test.prefixes that aren't whole bytes, and the edges' terminated with signal ABRT with stderr:
       thread 1745750 panic: integer does not fit in destination type
```

::: quiz What's wrong?
- [ ] The mask should be shifted right, not left
- [x] For a /0 the shift is 32, which doesn't fit a u5 (a u32 can only be shifted by 0 to 31): a /0 needs its own case, a mask of 0
- [ ] ~@as(u32, 0) is 0
- [ ] prefix should be a u8

The edges of a range are where bit code breaks. `if (net.prefix == 0) return 0;` first.
:::

## Build it

### Exercise

Splitting a network: `zig build netinfo -- 192.168.1.0/24 split 26` lists the four /26 subnets inside the /24 (their
networks, broadcasts and host ranges). Add `Subnet.split(new_prefix)` returning an iterator, and refuse a new prefix
that's smaller than the old one or over 32. Tests first: a /24 into four /26s; a /24 into a single /24; `split 23`
refused.

```sh
zig build test --summary all
```
