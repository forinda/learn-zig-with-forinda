---
title: "Dijkstra with a heap"
description: "Any non-negative weights, a binary heap deciding what to settle next, and the measurement that shows the heap winning 116x on a sparse graph and barely at all on a dense one."
group: "Shortest paths"
order: 3
step: 21-dijkstra
level: "standard"
---

# Dijkstra with a heap

A queue works for equal weights and a deque for 0 and 1. For any other weights, the next node to finish is not
at the front of anything, and finding it is the whole problem.

## The argument, and where it is used

Take the unfinished node with the smallest distance. It cannot improve later — every other route to it starts by
leaving some node that is already at least as far away, and no edge subtracts.

Read that last clause again, because it is the entire reason this page is not the last one in the stage. **No
edge subtracts.** Allow a negative weight and the argument collapses, which is [step 22](/contests/shortest-paths/04-bellman-ford).

## The heap

"The unfinished node with the smallest distance" is a job for a binary heap. Nothing in it is sorted — the array
is not in order and never becomes so — but the smallest is always at the front, and restoring that after a push
or a pop is one walk up or down.

<<< @/code/projects/contests/steps/21-dijkstra/src/heap.zig#push

<<< @/code/projects/contests/steps/21-dijkstra/src/heap.zig#pop

Popping swaps with the **smaller** child, not either one. Swapping with the larger would put a bigger value above
a smaller one — breaking exactly the property the walk is there to restore.

## The search

<<< @/code/projects/contests/steps/21-dijkstra/src/dijkstra.zig#search

One detail does real work. A node can be pushed more than once, because a shorter route to it may turn up before
it is settled. Rather than find the old entry and lower it — which needs a heap you can index into, and a map
from node to position to maintain — the stale copy is left in and skipped when it surfaces.

That costs memory: `room` holds one entry per **edge**, not one per node. It buys a heap with no bookkeeping,
and the skip is a single comparison.

## What the heap is worth

<<< @/code/projects/contests/steps/21-dijkstra/src/main.zig#scanning

The alternative is to find the nearest unsettled node by scanning all of them, which is $O(n^2 + m)$ and needs no
heap at all:

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, 524288 nodes, 4194304 edges, weights 1 to 1000

with a binary heap         297.41 ms
  furthest node is 2844 away
  14.1 million edges a second, at log2(524288) = 19 per heap operation

20000 nodes, 60000 edges: the same algorithm, two ways of picking the next node
  heap, O(m log n)           2.162 ms
  scan,  O(n^2 + m)        251.780 ms
  same answer: yes, heap 116x faster
```

**116×** on a sparse graph. Which looks like a settled question until the graph is dense:

```text
1500 nodes but 899727 edges, so m is close to n^2
  heap                       1.537 ms
  scan                       2.503 ms
  same answer: yes, and the heap's lead is now 1.63x
```

From 116× to 1.63×. When $m$ is near $n^2$, $O(m \log n)$ and $O(n^2 + m)$ are the same order with the heap
paying an extra $\log n$ — and the scan's inner loop is a flat array walk the machine likes much better than
pointer-free but branch-heavy heap surgery.

The lesson is not that the heap is unnecessary. It is that "use a heap" is advice about sparse graphs, and
almost every contest graph is sparse, so the advice is nearly always right — and knowing *why* tells you the one
case where it is not.

## In the project

The exhaustive test runs every source of 600 random weighted graphs against relaxing until nothing changes, with
zero included among the weights on purpose: zero is where the settling argument is tightest, since a node can be
pushed at a distance equal to the one being drained.

There is a test for the stale entry specifically — a graph where node 1 is pushed at 100 and again at 2, so an
implementation that let the stale 100 overwrite the 2 would fail it. And the heap has a test asserting its array
is *not* sorted, because "the smallest is at the front" is a much weaker claim than sorting, and confusing the
two is how people conclude a heap is slower than it is.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/21-dijkstra/src/dijkstra.zig [dijkstra.zig]
<<< @/code/projects/contests/steps/21-dijkstra/src/heap.zig [heap.zig]
<<< @/code/projects/contests/steps/21-dijkstra/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shortest-paths/03-dijkstra) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
