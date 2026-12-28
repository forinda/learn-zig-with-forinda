---
title: "Why TCP is shaped like that"
description: "Check your understanding of congestion control: slow start, halving on loss, why the rule must be shared, the retransmission timeout, and why loss costs more than the packets lost."
group: "Protocols from scratch"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 03-congestion
competency: "I can explain why a protocol is shaped the way it is, and measure it"
---

# Why TCP is shaped like that

**Read first:** [Why TCP is shaped like that](/projects/protocols/03-congestion) in Projects. This lesson checks
you understood it.

## Recall

::: quiz Why does a new connection start by sending a single packet?
- [ ] Because the first packet carries the handshake and must travel alone
- [x] Because it has no way of knowing the path's capacity, and one is the refusal to guess
- [ ] Because operating systems limit the first send to one packet
- [ ] To measure the round trip before sending anything else

The capacity is shared with senders who come and go. Nothing can tell you it in advance, so the sender starts at
the smallest possible number and doubles until something breaks.
:::

::: quiz Halving the window on loss is described as more than politeness. Why?
- [ ] Because halving recovers faster than any other factor
- [ ] Because the specification requires exactly one half
- [x] Because every sender follows the rule, and one that did not would take capacity from those that do
- [ ] Because a halved window matches the buffer size of most routers

It is one of the few places where a protocol's correctness rests on nearly all of its implementations choosing to
cooperate. A sender that keeps its window is not just impolite, it is rewarded for it.
:::

::: quiz From the sending end, what distinguishes a lost packet from a slow one?
- [x] Nothing: the only tool is to wait for a timeout and send it again
- [ ] An ICMP message names the router that dropped it
- [ ] The receiver sends a negative acknowledgement
- [ ] The checksum fails on a late packet

Which is why the timeout has to be longer than a round trip. Set it too short and a struggling path fills with
copies of packets that were merely late.
:::

## Predict

```zig
var sender: Sender = .init();
sender.window = 16;
sender.onLoss();
for (0..8) |_| sender.onAck();
```

::: quiz What is `sender.window`?
- [ ] 16, back where it started
- [ ] 9 exactly
- [x] About 8.95
- [ ] 32

The loss halves it to 8 and sets the threshold to 8, so the growth is now additive: each ack adds `1/window`, and
the window moves as it goes. Eight acks give 8.95, not 9 — which is "about one per round trip", the straight line
rather than the doubling.
:::

## Fix it

This is the retransmission timeout:

```zig
const rto_ms: u64 = 100;
...
if (in_a_row == in_flight) {
    for (0..in_a_row) |_| sender.onAck();
} else {
    stats.retransmits += in_flight - in_a_row;
    sender.onLoss();
    stats.ms += rto_ms;
}
```

::: quiz Set `rto_ms` to 10, below the 20 ms round trip, and run the table again. What happens?
- [x] Twenty percent loss gets **faster** — 3,410 ms instead of 8,180 — with the same 96 retransmissions
- [ ] Packets that were only in flight get resent, so the link carries more copies and gets slower
- [ ] The run never finishes, because no acknowledgement arrives in time
- [ ] Nothing changes: the timeout only applies after a loss is confirmed, and losses are unchanged

Run it. The timeout got cheaper and nothing else moved, because this simulation decides what arrived **before**
it charges the timeout. A short timeout here is free speed.

That is the model's limit, not a fact about TCP. A real sender cannot tell a lost packet from a late one, so a
timeout shorter than the round trip makes it declare healthy packets lost, resend them, and halve its window for
a loss that never happened. Knowing which of the two you are looking at is the point of this question.
:::

## Build it

Run the tests for this step:

```sh
cd code/projects/net/steps/03-congestion
zig build test
```

Ten pass for the sender and three for the link. The one holding the whole table up is `the same seed gives the
same run` — without it, every number on the page would be a different number tomorrow.

### Exercise

The run halves the window on any loss at all. Real TCP distinguishes two cases: three duplicate acknowledgements,
which mean a packet went missing but later ones are arriving, and a timeout, which means nothing is getting
through.

Add the gentler response for the first case — halve the window but keep sending, rather than paying the full
timeout — and run the table again. Report both tables. The question to answer from your own numbers is which loss
rates it helps at, and whether it helps at 20%.

