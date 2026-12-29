---
title: "The minimum cut"
description: "Max-flow min-cut, the proof as two inequalities meeting, and the cut read off a finished flow by one search instead of enumerating 2^2998 splits."
group: "Flows and matching"
order: 3
step: 27-min-cut
level: "standard"
---

# The minimum cut

A **cut** splits the nodes in two, source on one side and sink on the other. Its cost is the total capacity
crossing from the source's side to the sink's. The cheapest cut is the network's real bottleneck: cut those
edges and nothing gets through at all.

Max-flow min-cut says the maximum flow equals the minimum cut. It is the most useful theorem in this stage,
because it turns a number into an explanation.

## The proof, as two inequalities meeting

**Flow ≤ every cut.** Everything reaching the sink crosses every cut at least once, and a cut's edges cannot
carry more than their capacity. So no flow beats the cheapest cut.

**Some cut ≤ the flow.** When the flow is maximum there is no route left with spare capacity, so the nodes
reachable from the source in the residual network do not include the sink. Take those as the near side. Every
edge leaving it is saturated — or its far end would have been reachable. Every edge entering it carries nothing
— or the residual pointing back would have been reachable. So that cut's cost is exactly the flow.

The two together force equality. And the second half is also the algorithm.

## Reading the cut off

<<< @/code/projects/contests/steps/27-min-cut/src/cut.zig#reach

One search over the residual network, after the flow is finished. That is the whole thing.

<<< @/code/projects/contests/steps/27-min-cut/src/cut.zig#cost

Note which array the cost reads. The flow has **spent** `capacity`, so an edge that was 7 and is now 0 still
costs 7 to cut; the original capacities have to be kept separately. Getting this wrong gives a cut of zero and a
very confusing afternoon.

## What it names

```text
$ zig build run -Doptimize=ReleaseFast
flow 14, cut 14 - equal: yes
  near side: source a b
  the edges to cut: a->c(4) b->d(3) a->d(2) b->c(5)
  Cut those and nothing gets through. Nothing cheaper does.
```

Four edges, totalling 14. Not a number about the network — a list of the specific pipes that are the problem.

## Against enumerating the splits

<<< @/code/projects/contests/steps/27-min-cut/src/main.zig#exhaustive

```text
12 nodes, 50 edges, capacities 1 to 20
  one flow then one search        0.001 ms   cut 7
  every one of 1024 splits        0.108 ms   cut 7
  same answer: yes, and the flow is 110x faster at 12 nodes
```

110× at twelve nodes, which is the least interesting part of that measurement. The interesting part is the
exponent:

```text
3000 nodes, 24000 edges
  flow 103352 in 1146.68 ms, 5043 searches
  cut 103352, splitting the nodes 344 against 2656
  flow equals cut: yes
  Enumerating splits here would mean 2^2998 of them.
```

A second, for a cut over 3,000 nodes, split 344 against 2,656. The brute force has $2^{2998}$ splits to look at
and will not finish before the heat death of anything. The flow never enumerates a split; it reads one off.

## Why this matters more than the number

A maximum flow answers "how much?". The cut answers "why not more?", and in a contest that difference is often
the difference between a partial answer and a full one:

- **Fewest edges to remove to disconnect two nodes** — give every edge capacity 1; the min cut is the answer.
- **Which constraint is binding** — the cut names it, as [step 29](/contests/flows/05-modelling) shows on a
  supply problem.
- **The largest matching's dual** — [step 28](/contests/flows/04-matching) reads the cut as a set of nodes and
  gets König's theorem for free.

## In the project

Two exhaustive tests. The first checks, on 500 random networks, that the cut named equals the flow **and** is no
worse than the cheapest of all $2^7$ splits — the construction being correct and it being optimal are separate
claims, and the test makes them separately.

The second checks the proof's second half directly rather than arguing it: on 300 networks, every edge leaving
the near side is saturated and every edge entering it carries nothing. If that ever failed, the theorem's proof
would be the thing at fault, not the code.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/27-min-cut/src/cut.zig [cut.zig]
<<< @/code/projects/contests/steps/27-min-cut/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/flows/03-min-cut) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
