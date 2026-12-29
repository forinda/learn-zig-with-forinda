---
title: "Negative weights"
description: "Bellman-Ford gives up Dijkstra's cleverness to handle edges that subtract, and gets something back: it can tell you no shortest path exists, and name the cycle that proves it."
group: "Shortest paths"
order: 4
step: 22-bellman-ford
level: "hard"
---

# Negative weights

Dijkstra settles the nearest unfinished node and never looks at it again. That needs every edge to be
non-negative. Allow one that subtracts and a route that looks long now can turn cheap later — so a settled node
may have been settled too soon.

## Giving up the cleverness

<<< @/code/projects/contests/steps/22-bellman-ford/src/bellman.zig#rounds

No heap, no order, no choosing. Relax **every** edge, $n - 1$ times.

The bound is not arbitrary. A shortest path visits at most $n$ nodes, so it has at most $n - 1$ edges, and after
the $k$th round every shortest path of $k$ edges or fewer is correct. $O(nm)$, far worse than Dijkstra.

## What the extra round is for

Here is the part worth the price. After $n - 1$ rounds every shortest path is found, so an $n$th round should
change nothing. If it **does** change something, there is no shortest path at all: some route can be gone round
again to get cheaper, for ever.

That is a negative cycle, and detecting it is a question Dijkstra cannot even ask.

## Not as slow as the bound

```text
$ zig build run -Doptimize=ReleaseFast
20000 nodes, 60000 edges, all weights positive
  Bellman-Ford             2.57 ms   furthest node 5291
  a negative cycle:   no
  17 rounds, not the 19999 the bound allows: a round that changes nothing ends it
  so 1020000 relaxations rather than n*m = 1199940000
```

**17 rounds, not 19,999.** A round that changes nothing means every later round would change nothing either, so
the loop can stop — and 1.02 million relaxations happen instead of 1.2 billion, a thousandfold difference
between the bound and the run.

The bound is still the bound: a graph built to need every round will take every round. But $O(nm)$ describes the
worst case and not this one, and the gap is worth knowing before you reject the algorithm on paper.

## Naming the cycle

Saying "there is one" is easy. Showing it is the part worth writing:

<<< @/code/projects/contests/steps/22-bellman-ford/src/bellman.zig#witness

Two details. Every distance starts at **0** rather than one source at 0 and the rest at infinity, which makes
every node a source at once and finds a cycle anywhere in the graph rather than only one the source can reach.

And the witness from round $n$ may not be *on* the cycle — only reachable from it. Stepping back $n$ times along
the predecessors is guaranteed to land inside it, because $n$ steps cannot stay on a path of fewer than $n$
nodes. From there, walk until the start comes up again.

```text
2000 nodes, 6000 edges, weights from -40 to 60
  a negative cycle of 31 nodes, total weight -109, found in 9.76 ms
  first few nodes: 1950 1951 1952 1953 1954 1955 664 665 ...
  Going round it again costs less than not going. There is no shortest path to report.
```

The program does not take its own word for it: it looks each consecutive pair up in the edge list and adds the
weights, so the −109 is measured off the graph rather than carried out of the algorithm.

## Choosing it

- **Any negative edge** → Bellman-Ford. Dijkstra is not slow here, it is wrong.
- **The question is "is there a profitable loop?"** → Bellman-Ford, and ignore the distances.
- **No negative edge** → Dijkstra, which is faster by the $n$ in $O(nm)$.

A negative *edge* is not a negative *cycle*, and the difference matters: a graph can be full of negative edges
and still have a perfectly good answer, as long as no loop among them is negative overall.

## In the project

The exhaustive test checks the **verdict** against an independent method — keep relaxing well past $n$ rounds,
and see whether anything still moves — rather than against another implementation of the same idea. When the
verdict is "no cycle" it also compares the distances.

Among the targeted tests: a negative edge that is not a negative cycle, and a negative cycle the source cannot
reach, which must not spoil an otherwise fine answer. The witness test does not check the cycle's length against
a number; it checks that consecutive nodes are joined by real edges and that the total is negative, which is what
"it found a negative cycle" actually means.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/22-bellman-ford/src/bellman.zig [bellman.zig]
<<< @/code/projects/contests/steps/22-bellman-ford/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shortest-paths/04-bellman-ford) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
