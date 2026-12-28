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
if (arrived == in_flight) {
    for (0..arrived) |_| sender.onAck();
} else {
    stats.retransmits += in_flight - arrived;
    sender.onLoss();
    stats.ms += rto_ms;
}
```

::: quiz What happens if `rto_ms` is set to 5, below the 20 ms round trip?
- [ ] Nothing: the retransmission is sent sooner and the run finishes faster
- [ ] The run never finishes, because no acknowledgement ever arrives in time
- [x] Packets that were only in flight get sent again, so a loaded link carries more copies and gets slower
- [ ] The window stops growing

A timeout shorter than the trip declares healthy packets lost. The sender then repeats them and halves its window
for a loss that never happened, which is how a slow link is turned into a broken one.
:::

## Build it

Run the tests for this step:

```sh
cd code/projects/net/steps/03-congestion
zig build test
```

Nine pass for the sender and three for the link. The one holding the whole table up is `the same seed gives the
same run` — without it, every number on the page would be a different number tomorrow.

### Exercise

The run halves the window on any loss at all. Real TCP distinguishes two cases: three duplicate acknowledgements,
which mean a packet went missing but later ones are arriving, and a timeout, which means nothing is getting
through.

Add the gentler response for the first case — halve the window but keep sending, rather than paying the full
timeout — and run the table again. Report both tables. The question to answer from your own numbers is which loss
rates it helps at, and whether it helps at 20%.

## Stretch

Every row of the table uses seed 7. One seed is one draw: the shape is right, but the exact milliseconds are an
accident of which packets were unlucky.

Run each loss rate across fifty seeds and report the median and the spread. Then decide, from what you find,
whether the page should quote a single run or a median — and if the spread is wide, whether a reader could be
misled by the single-run table it quotes now.
