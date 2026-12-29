---
title: "Breadth first"
description: "A queue finds shortest paths when every edge costs the same, in one pass instead of one sweep per layer, and the flat graph layout every later step in the stage reuses."
group: "Shortest paths"
order: 1
step: 19-breadth-first
level: "warm-up"
---

# Breadth first

[Graphs](/guide/data-structures/31-graphs) in part 5 built the structure. This stage asks one question of it —
what is the cheapest way from here to there — five times, because the right answer depends entirely on what the
edges cost.

The first case is the one where they all cost the same.

## Two arrays, not a list of lists

A neighbour list per node means one allocation per node and a pointer chase per edge. A contest graph is built
once and read many times, so it is better stored flat, the way a Fenwick tree is:

<<< @/code/projects/contests/steps/19-breadth-first/src/graph.zig#build

Two passes. Count each node's edges, turn the counts into starting offsets, then place the edges, advancing each
node's cursor as it goes. The cursors each finish sitting where the *next* node starts, which is why the last
loop shifts them back down rather than recomputing them.

Every later step in this stage reuses this layout.

## The queue

<<< @/code/projects/contests/steps/19-breadth-first/src/graph.zig#bfs

The argument for why it works is one sentence: nodes leave the queue in **nondecreasing** order of distance, so
the first time a node is seen is by a shortest path. Not *increasing* — a layer can hold many nodes, and they all
leave at the same distance. What never happens is a node leaving before one that is nearer.

**And that argument uses equal weights.** Every step in the stage after this one is about what to do when it no
longer holds.

## What the queue is worth

<<< @/code/projects/contests/steps/19-breadth-first/src/main.zig#sweeps

The obvious alternative is to relax every edge over and over until a sweep changes nothing. It is correct, and
the diameter **bounds** how many sweeps it needs — though, as the numbers below and the note after them show, it
does not predict them:

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, 524288 nodes and 4194304 edges

building the graph      15.96 ms
one search              36.55 ms
524288 of 524288 nodes reached, the furthest 9 steps away
129 million nodes and edges a second

a ring of 20000, where the far side is 10000 steps away
  one search                  0.120 ms
  relax until stable        382.657 ms, 9999 sweeps
  same answer: yes, and the queue is 3196x faster
```

Note which graph the comparison is run on. The big random graph is a **bad** place to see the difference: four
million chords put everything nine steps from everything, so sweeping converges in a handful of rounds and the
queue only wins by about 2×.

The ring is the honest case. No shortcuts, the far side 10,000 steps away, and sweeping needs **9,999 rounds**
against the queue's single pass — 3,196× on the clock. A measurement that flatters an algorithm is worth less
than one that shows where its advantage comes from.

One thing the 9,999 is *not*: one round per layer. The sweep writes distances in place and scans nodes `0..n`, so
an answer travelling the way the scan runs crosses the whole graph in a single round. On this ring the forward
half does exactly that; it is the backward half, running against the scan, that costs a round per node. Renumber
the nodes and the count changes without the graph changing at all. The diameter is a ceiling, not a formula.

## Where it stops working

<<< @/code/projects/contests/steps/19-breadth-first/src/main.zig#weighted

```text
a graph where one edge is worth 10 and the rest 1:
  the search says node 3 is 1 step away, cost 10
  going the long way is 3 edges, cost 3
```

One hop, at a cost of 10, against three hops costing 1 each. Counting steps picks the one that costs more.

That is not a bug to fix in the search. It is the search answering the question it was asked — *fewest edges* —
when the question was *cheapest route*. The next four steps are four different answers to the second question,
and which one you want is decided by the weights.

## In the project

The exhaustive test runs every source of 500 random graphs against relaxing until nothing changes, which is the
slow version with no queue in it to be wrong.

There is also a test on the offsets themselves, pinning `starts` to `{0, 2, 2, 4}` for a graph whose middle node
has no edges at all — the empty run between two full ones is where the shift-back-down is easiest to get wrong.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/19-breadth-first/src/graph.zig [graph.zig]
<<< @/code/projects/contests/steps/19-breadth-first/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shortest-paths/01-breadth-first) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
