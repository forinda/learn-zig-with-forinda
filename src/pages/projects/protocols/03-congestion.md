---
title: "Why TCP is shaped like that"
description: "Slow start, additive increase and multiplicative decrease, a retransmission timeout, and what loss costs measured over a link that drops packets on purpose."
group: "Protocols from scratch"
order: 3
step: 03-congestion
---

# Why TCP is shaped like that

[Part 11](/guide/networking/56-tcp-sockets) used TCP as what it looks like from above: a pipe where bytes come out
in the order they went in. This step is about why that pipe behaves the way it does — why a download starts slowly
and speeds up, why one lost packet costs far more than one packet's worth of time.

There is one question underneath all of it, and it has no clean answer: **how fast should a sender send?**

Nobody can be told. The capacity of the path is shared with every other sender using it, and they arrive and leave
without warning. The only way to learn it is to send more until something is lost, and the only signal that you
went too far is the loss itself.

::: warning The link here is arithmetic, not a wire
`link.zig` drops packets by asking a seeded random number generator, and the clock is a counter the simulation
advances. That is deliberate: a real lossy network gives a different answer every run and none of them can be
checked, and CI builds this on three operating systems.

So the table below is not a measurement of a journey across the internet. It is a measurement of **the sender's
behaviour** over a link whose loss and delay are controlled. The algorithm is real; the link is a model of one.
:::

## Starting slow

A new connection knows nothing about the path. It sends one packet.

That is not a guess at the capacity — it is a refusal to guess. Then, for every packet acknowledged, it sends one
more, which doubles the window every round trip:

```
round trip 1:  1 packet
round trip 2:  2
round trip 3:  4
round trip 4:  8   ...
```

This is called **slow start**, which is a poor name: it starts slow and accelerates exponentially. It is how a
connection finds the rough size of the path in a few round trips rather than a few thousand.

## Backing off

Then something is lost, and the window halves:

<<< @/code/projects/net/steps/03-congestion/src/congestion.zig#sender

Two numbers in that code carry the behaviour. Below the threshold the window grows by one **per ack** — doubling
each round trip. Above it, by one per round trip — a straight line. Doubling to find the ceiling, crawling once
near it.

Halving on loss is not politeness, and this is the part worth sitting with. Every sender sharing the link follows
this rule, and a sender that did not — one that kept its window where it was — would take capacity from the ones
that did. The rule only works because it is the same for everyone, which makes it one of the few places where a
protocol's correctness depends on nearly all of its implementations choosing to cooperate.

## Waiting for something that is not coming

From the sending end, a lost packet and a slow one look identical. Nothing says which. The only tool is a
**retransmission timeout**: wait, and if no acknowledgement arrives, send it again.

<<< @/code/projects/net/steps/03-congestion/src/congestion.zig#run

The timeout has to be longer than a round trip, and a sender that sets it too short makes a bad link worse — it
fills a struggling path with copies of packets that were merely late. The step uses a fixed 100 ms, where a real
sender measures the round trip continuously and adapts.

## What loss costs

Two hundred packets, ten milliseconds each way, at five loss rates:

```
$ zig build run
  loss   delivered   sent twice   simulated ms
     0%         200            0            160
     1%         200           24            920
     5%         200           53           2560
    10%         200           62           4700
    20%         200           96           8180
```

Every packet arrives at every rate. That is what the retransmissions buy, and it is the promise TCP makes.

The cost is in the last column. One percent loss — one packet in a hundred, which sounds like nothing — takes
**5.75 times** as long as a clean link. At twenty percent it is **51 times**.

That is wildly out of proportion to the loss, and the reason is that loss does not just cost the lost packet. It
costs the retransmission timeout, and it halves the window, so the sender spends the next several round trips
climbing back to where it already was. Lose a packet near the start and every packet after it travels through a
smaller window.

This is why a connection over a weak link feels much worse than its loss rate suggests, and why "one percent of
packets" is never a small problem.

::: tip Try it
Change the seed and run again: the numbers move, because which packets are unlucky changes, but the shape does
not.

Then set `rto_ms` to 10 and run it again. Twenty percent loss drops from 8,180 ms to 3,410 ms with **exactly the
same 96 retransmissions** — the timeout got cheaper and nothing else changed. That is worth understanding rather
than dismissing: this simulation decides what arrived *before* it charges the timeout, so a short timeout here is
free speed.

A real sender has no such luxury. It cannot tell a lost packet from a late one, so a timeout shorter than the
round trip makes it declare healthy packets lost, resend them, and halve its window for a loss that never
happened. Our model cannot show that, and the page would be lying if it claimed otherwise. Making it show that —
a packet that is late rather than lost — is the exercise in the lesson.
:::

Next, a protocol that puts many conversations on one connection: [HTTP/2](/projects/protocols/04-http2).

## In the project

`src/congestion.zig` is the sender, `src/link.zig` the link it sends over, and `main.zig` prints the table:

<<< @/code/projects/net/steps/03-congestion/src/main.zig#table

The project's files:

::: code-group
<<< @/code/projects/net/steps/03-congestion/src/congestion.zig [congestion.zig]
<<< @/code/projects/net/steps/03-congestion/src/link.zig [link.zig]
<<< @/code/projects/net/steps/03-congestion/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/protocols/03-congestion) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
