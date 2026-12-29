---
title: "Every pair"
description: "Check your understanding of what the kth round means, why k must be the outer loop, and why Floyd-Warshall's time barely moves when the graph gets sparse."
group: "Shortest paths"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 23-every-pair
competency: "I can find shortest paths with the right algorithm for the weights"
---

# Every pair

**Read first:** [Every pair](/contests/shortest-paths/05-every-pair) in Contests. This lesson checks you
understood it.

## Recall

::: quiz What does the $k$th round of Floyd-Warshall mean?
- [ ] Every path of at most $k$ edges is now correct
- [x] Every path that passes only through nodes `0..k` is now correct
- [ ] Node $k$ is now settled
- [ ] The $k$ nearest pairs are now correct

It is about which nodes a path may pass *through*, not how many edges it has — the difference from
Bellman-Ford's rounds.
:::

::: quiz Why must `k` be the outer loop?
- [ ] For cache locality
- [x] With `k` inside, a round uses values that already allow detours it has not sanctioned yet, and the induction fails
- [ ] Because the matrix is row-major
- [ ] So the diagonal stays zero

The step tests it, with a chain whose intermediate nodes come in descending order.
:::

::: quiz Floyd-Warshall took 312 ms dense and 258 ms sparse, while Dijkstra went from 467 ms to 142 ms. Why did one barely move?
- [ ] The sparse matrix fits in cache
- [x] Floyd-Warshall never looks at the edges — it works on an $n \times n$ matrix, which is the same size however many edges there are
- [ ] The sparse graph has fewer reachable pairs
- [ ] Dijkstra's heap is slower on dense graphs

Its cost depends on $n$ alone. That is the whole basis for choosing between them.
:::

::: quiz A billion inner steps ran in 312 ms, about 0.3 ns each. What does that say about reading $O(n^3)$ off the page?
- [ ] That the complexity is wrong
- [x] That the order tells you how the cost grows, not which algorithm is faster at the size in front of you — this inner loop has no unpredictable branch and walks memory in order
- [ ] That the measurement must be flawed
- [ ] That $n = 1000$ is too small to measure

The same point as Bellman-Ford's 17 rounds against a bound of 19,999.
:::

## Predict

::: quiz After Floyd-Warshall, `d[2 * n + 2]` is −4. What does that mean?

- [x] Node 2 can get back to itself for less than nothing, so the graph has a negative cycle and no all-pairs answer exists
- [ ] Node 2 is unreachable
- [ ] The matrix was not initialised with zeroes on the diagonal
- [ ] Node 2 is 4 cheaper than the average node

The diagonal starts at 0 and only a negative cycle can lower it, which makes a single pass over it the whole
detection.
:::

## Fix it

::: quiz This initialisation gives wrong answers for most pairs. What is missing?

```zig
@memset(d, far);
// edges written in here
floydWarshall(n, d);
```

- [ ] `far` should be `maxInt(i64)`
- [x] Zero on the diagonal — `d[v][v]` is a node's distance to itself, and `far` says it cannot reach itself at all
- [ ] The matrix should be initialised to 0 throughout
- [ ] Each edge must be written in both directions

Check what actually breaks before you answer, because it is narrower than it looks. With `0 → 1` costing 1 and
`1 → 2` costing 2, the loops still find `0 → 2` at 3 without any diagonal zeroes: the detour reads `d[0][1]` and
`d[1][2]`, and neither is on the diagonal. The multi-hop answers are fine. What is wrong is every `d[v][v]`,
left at `far` — so "can this node get back to itself, and for how much" has no answer, and the negative-cycle
test, which is exactly that question, cannot work.
:::

## Build it

```text
$ cd code/projects/contests/steps/23-every-pair
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover a worked example, the diagonal staying zero without a negative cycle and turning negative with
one, the loop order mattering, and 800 random graphs against relaxation from every source.

### Exercise

Recover the routes, not only their lengths. Keep a `through` matrix recording which `k` improved each pair, and
write a function that expands a pair into the full list of nodes. Test that the path it gives is a real path and
that its weights add up to the matrix entry.

Then make the same loops answer a different question: replace `min` and `+` with `or` and `and`, and the matrix
stops holding distances and starts holding "can `a` reach `b` at all". That is the transitive closure, and it is
the same three loops.

## Stretch

Five algorithms, one table, one decision. These three attack the decision.

- **Find the density where the choice flips.** The page shows Floyd-Warshall ahead at 300,000 edges and behind at
  10,000. Hold $n = 1000$ and sweep the edge count to find where the two curves cross, then do it again at
  $n = 300$ and $n = 2000$. The crossing is a density, not an edge count — check whether that is really what
  your numbers say.
- **Make Dijkstra wrong, deliberately.** Not with this stage's code: its weights are `u32`, so a negative edge
  cannot be written down, and its search re-queues a node whenever the distance improves rather than settling it
  for good — which is enough to get the right answer anyway. Write the textbook version instead, the one with a
  `settled` array that never reopens a node, over `i64` weights. Then build the smallest graph with one negative
  edge where it returns an answer *worse than a route you can point at*. Four nodes is enough. Then explain, in
  terms of the settling argument, which node was settled too soon — and why re-queueing hides the error at the
  cost of the bound.
- **Weigh the memory, which no page here has.** Floyd-Warshall needs $n^2$ of `i64`: at $n = 20000$ that is
  3.2 GB, and the graph itself might be a few megabytes. Work out the largest $n$ each of the five algorithms
  handles in 256 MB, and you will find the table's ordering by *time* is not its ordering by *size*. A problem
  that states a memory limit has already chosen for you.
