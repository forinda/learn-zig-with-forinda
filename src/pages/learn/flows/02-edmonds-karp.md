---
title: "Edmonds-Karp"
description: "Check your understanding of why shortest augmenting paths remove the capacities from the bound, and why the queue loses on unit capacities and wins 71x on mixed ones."
group: "Flows and matching"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 26-edmonds-karp
competency: "I can compute a maximum flow and read off its minimum cut"
---

# Edmonds-Karp

**Read first:** [Edmonds-Karp](/contests/flows/02-edmonds-karp) in Contests. This lesson checks you understood
it.

## Recall

::: quiz What single change turns $O(E \cdot F)$ into $O(V \cdot E^2)$?
- [ ] Storing edges in pairs
- [x] Always augmenting along the shortest route with spare capacity, found by a breadth-first search
- [ ] Pushing one unit at a time
- [ ] Sorting the edges by capacity

The data structure and the pushing are unchanged. Only the route choice differs.
:::

::: quiz Why does no capacity appear in the new bound?
- [ ] Because capacities are assumed to be 1
- [x] Because the argument counts saturations per edge, bounded by how far nodes can be from the source, and
  neither depends on how large a capacity is
- [ ] Because the flow is computed in one pass
- [ ] Because the queue visits each node once

Each edge is saturated $O(V)$ times, giving $O(V \cdot E)$ augmentations of $O(E)$ work.
:::

::: quiz On the layered network of unit capacities, the queue was 2.4× **slower**. Why?
- [ ] It found a smaller flow
- [x] Both make one search per unit of flow, and a breadth-first search scans the whole frontier while a
  depth-first search dives straight to the sink
- [ ] The layered graph has no residual edges
- [ ] The queue allocates memory per search

On unit capacities every route carries 1 whatever you do, so choosing a better route buys nothing.
:::

::: quiz And on 400 nodes with capacities 1 to 1000 it won by 71×, on 137× fewer searches. What changed?
- [ ] The graph was smaller
- [x] With mixed capacities a long route tends to have a small bottleneck, so a stack's searches each push very
  little; the shortest route tends to carry more
- [ ] The queue skips saturated edges and the stack does not
- [ ] The flow value was larger

3,833 searches against 28 for the same answer.
:::

## Predict

::: quiz A network has `0→1→2→3` with every edge at capacity 5, and a direct `0→3` at capacity 1. What does the
first breadth-first augmentation push?

- [x] 1, along the direct edge — it is the shortest route, not the best one
- [ ] 5, along the long route
- [ ] 6, both routes at once
- [ ] 1, and then the algorithm stops

The step has a test for exactly this: the queue finds the shortest route, and "shortest" is counted in edges,
never in capacity.
:::

## Fix it

::: quiz This `walkBack` computes the bottleneck correctly and pushes the wrong amount. What is wrong?

```zig
var at = sink;
while (at != source) {
    const e: usize = @intCast(came[at]);
    bottleneck = @min(bottleneck, net.capacity[e]);
    net.push(e, bottleneck);
    at = net.to[e ^ 1];
}
```

- [ ] `net.to[e ^ 1]` should be `net.to[e]`
- [x] It pushes while still computing the minimum, so edges near the sink are pushed by a bottleneck found
  before the narrower edges further back were seen
- [ ] `bottleneck` should start at zero
- [ ] The loop should run from source to sink

Two passes are needed: one to find the bottleneck of the whole route, one to spend it. Fusing them pushes
different amounts along different edges of the same route, which breaks conservation.
:::

## Build it

```text
$ cd code/projects/contests/steps/26-edmonds-karp
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover the worked example, the cancelling shape, an unreachable sink found in one search, the shortest
route being taken over the fatter one, and 400 random networks against both the depth-first version and the
cheapest of all $2^7$ splits.

### Exercise

Count the searches the two versions make on graphs between the page's two extremes. Start with all capacities 1
and raise the spread a step at a time, plotting search count against spread for both. Predict first where the
lines cross.

Then implement Dinic's algorithm, which groups the augmentations of each distance into one phase and reaches
$O(V^2 E)$. Measure it against both on the layered network — the graph where Edmonds-Karp lost — and say whether
the phases recover the 2.4×.
