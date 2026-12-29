---
title: "Every pair"
description: "Floyd-Warshall in three loops and no data structure, why k must be outermost, and the measurement that shows it beating n searches on a dense graph and losing on a sparse one."
group: "Shortest paths"
order: 5
step: 23-every-pair
level: "standard"
---

# Every pair

Four algorithms so far, all answering "from **this** node, how far is everything?". Sometimes the question is
every pair at once, and running Dijkstra $n$ times is one answer. Here is the other.

## Three loops

<<< @/code/projects/contests/steps/23-every-pair/src/floyd.zig#rounds

No heap, no adjacency list, no queue. A dense matrix and three nested loops.

The idea is one sentence. Let the nodes `0..k` be the only ones a path may pass **through**, and grow `k` by one
at a time. Allowing node `k` as well can only help a pair in one way — going to `k`, then on from `k` — so the
`k`th round asks that of every pair.

## Why k is outermost

This is the detail to get right, and it is not obvious from the code that it matters:

<<< @/code/projects/contests/steps/23-every-pair/src/floyd.zig#order

With `k` innermost, a round uses values that already allow detours it has not sanctioned yet, and the induction
the whole thing rests on is gone. The test builds a chain `0 → 3 → 2 → 1` — intermediate nodes in descending
order, so a single wrong-order pass cannot find the whole route — runs both, and checks the wrong one comes out
higher.

## Against n searches

<<< @/code/projects/contests/steps/23-every-pair/src/main.zig#dense

```text
$ zig build run -Doptimize=ReleaseFast
1000 nodes, 300203 edges: dense, so m is about n^2/3
  Floyd-Warshall, O(n^3)          446.8 ms
  Dijkstra from each node         473.4 ms
  1000000000 inner steps for 1000000 pairs, 0.4 ns each
  Floyd-Warshall is 0.94x the time of n searches here
```

A **billion** inner steps in 447 ms: 0.4 nanoseconds each, which is about one per clock cycle. The loop has no
branch that is hard to predict, no pointer to chase, and walks memory in order — so $O(n^3)$ with a tiny
constant beats $O(n \cdot m \log n)$ with a large one, at this density.

Then the same comparison on a sparse graph:

<<< @/code/projects/contests/steps/23-every-pair/src/main.zig#sparse

```text
1000 nodes but only 9897 edges: sparse
  Floyd-Warshall                  345.0 ms   barely moved: it works on the matrix
  Dijkstra from each node         142.7 ms
  n searches are now 2x faster
  Not quite untouched: the loop skips its inner body where a cannot reach k, so a sparser
  matrix does less work. The n^3 bound is set by the matrix's size either way, which is the
  point - but the small drop above is reachability, not noise.
```

Look at what moved. Dijkstra went from 473 ms to 143 ms, because its cost follows $m$ and $m$ fell by thirty
times. Floyd-Warshall went from 447 ms to 345 ms — a fifth, against Dijkstra's three quarters.

Be careful about *why* it barely moved, because "it never looks at the edges" overstates it. The loop does skip
its whole inner body when `a` cannot reach `k`, and a sparse matrix has more such rows, so the work genuinely
falls. What does not change is the bound: the matrix is $n^2$ cells whether the graph is full or nearly empty,
and the worst case stays $n^3$. The size of the matrix sets the ceiling; reachability decides how much of it the
run actually touches.

That is the choice, and it is about density rather than about which algorithm is cleverer.

## The whole stage, as one table

| Weights | Algorithm | Cost | Also gives |
| --- | --- | --- | --- |
| All equal | Breadth-first search | $O(n + m)$ | — |
| 0 or 1 | Deque search | $O(n + m)$ | — |
| Any non-negative | Dijkstra with a heap | $O(m \log n)$ | — |
| Any, including negative | Bellman-Ford | $O(nm)$ | negative cycles |
| Any, every pair at once | Floyd-Warshall | $O(n^3)$ | negative cycles, transitive closure |

Read down the first column. **The weights choose the algorithm**, and only when they leave more than one open —
every pair, or a dense graph — is there a judgment call left to make.

The costs in the third column are worth holding lightly. Bellman-Ford's $O(nm)$ took 17 rounds instead of 19,999
on a real graph, and Floyd-Warshall's $O(n^3)$ runs at a step per clock cycle. The order tells you how the cost
grows; it does not tell you which is faster today.

## In the project

The exhaustive test runs 800 random graphs against Bellman-Ford-style relaxation from every source in turn. The
program then cross-checks all 90,000 pairs of a 300-node graph against Dijkstra, which is a different algorithm
with a different data structure, so an error common to both is unlikely.

Weights stay positive in the all-pairs test for a reason worth stating: the all-pairs answer is only defined
when no cycle is negative, and Floyd-Warshall reports that case by leaving a negative number on the diagonal —
a node that can reach itself for less than nothing.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/23-every-pair/src/floyd.zig [floyd.zig]
<<< @/code/projects/contests/steps/23-every-pair/src/main.zig [main.zig]
:::

Stage 4 ends here. [Practice: shortest paths](/contests/shortest-paths/practice) has six more problems, including
two that are shortest-path problems only after you change what a node is.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shortest-paths/05-every-pair) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
