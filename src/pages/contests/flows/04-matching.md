---
title: "Matching"
description: "The flow problem that turns up more than flow does: pairing two groups, why capacity 1 everywhere expresses it exactly, and why the direct version is 19x faster than building the network."
group: "Flows and matching"
order: 4
step: 28-matching
level: "standard"
---

# Matching

Two groups and a list of allowed pairs. Pair up as many as possible, each used at most once. Workers and jobs,
students and places, rows and columns — this is the flow problem that turns up most, and often without the word
flow anywhere near it.

## Why it is a flow

Add a source joined to every left node, a sink joined from every right node, and give **every** edge capacity 1:

<<< @/code/projects/contests/steps/28-matching/src/matching.zig#asflow

Then a unit of flow is one pairing — it leaves one left node and arrives at one right node — the capacity-1 edge
from the source stops a left node being used twice, and the capacity-1 edge to the sink stops a right node being
used twice. Every constraint of the problem is a capacity, and nothing else needs saying.

**Nobody gets matched half way.** That is not an extra assumption: with whole-number capacities every augmenting
path pushes a whole number, so the flow is whole all the way through. The integrality is free.

## Why a greedy pass is not enough

```text
$ zig build run -Doptimize=ReleaseFast
left 0 allows only right 0; left 1 allows right 0 or 1
  matched 2 of 2
  right 0 <- left 0
  right 1 <- left 1
  A greedy pass in the other order gives right 0 to left 1 and matches only 1.
```

Two left nodes, two right nodes, and the order you consider them in decides whether you get 1 or 2. What fixes
it is **displacement**: when a right node is taken, ask its holder to move somewhere else.

<<< @/code/projects/contests/steps/28-matching/src/matching.zig#direct

That recursion is an augmenting path with the network left implicit. "Find a free right node, or displace
someone who can move" **is** "find a route with spare capacity", and the displacement is the residual edge.

## The direct version is faster

<<< @/code/projects/contests/steps/28-matching/src/main.zig#same

```text
2000 left, 2000 right, 16000 allowed pairs
  displacing directly           2.48 ms   2000 matched
  the same thing as a flow     48.26 ms   2000 matched, 2001 searches
  same answer: yes, and the direct version is 19x faster
```

**19×**, for the same algorithm. The direct version leaves the source, the sink and the capacities implicit, so
each search walks the allowed pairs instead of a network three times the size with two extra layers of
capacity-1 edges to traverse.

So: build the network when the problem is a flow, and write this when the problem is a matching. Knowing they
are the same thing is what lets you pick.

## König's theorem, for free

The smallest set of nodes touching every allowed pair equals the largest matching. That is max-flow min-cut
again, with the cut read as a set of nodes rather than a set of edges — so it needs no proof of its own.

<<< @/code/projects/contests/steps/28-matching/src/matching.zig#cover

```text
400 left, 400 right, 1200 pairs
  largest matching           381
  smallest covering set      381  (95 left nodes, 286 right)
  equal: yes, and it leaves 0 pairs uncovered
```

The cover is **built**, not asserted. An earlier draft of this page printed the matching and claimed the cover
existed by the theorem; building it and checking it covers every pair is a different and better claim, and it
costs about fifteen lines.

## In the project

The exhaustive test runs 600 random bipartite graphs three ways: the direct algorithm, the same problem as an
explicit flow network solved by Edmonds-Karp, and trying every assignment of left nodes to distinct right nodes.

The König test checks both directions on 400 graphs: that the largest matching equals the smallest covering set
found by brute force over all $2^{12}$ subsets, and that the construction produces a set of that size which
really does touch every pair.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/28-matching/src/matching.zig [matching.zig]
<<< @/code/projects/contests/steps/28-matching/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/flows/04-matching) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
