---
title: "Dijkstra with a heap"
description: "Check your understanding of why settling the nearest node is safe, what the stale-entry trick costs, and why the heap's 116x lead falls to 1.63x on a dense graph."
group: "Shortest paths"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 21-dijkstra
competency: "I can implement Dijkstra with a heap and say what it costs"
---

# Dijkstra with a heap

**Read first:** [Dijkstra with a heap](/contests/shortest-paths/03-dijkstra) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why is it safe to settle the unfinished node with the smallest distance?
- [ ] Because the heap keeps the array sorted
- [x] Because every other route to it starts by leaving a node already at least as far away, and no edge subtracts
- [ ] Because each node is pushed only once
- [ ] Because the weights are integers

The second clause is the one the next step takes away.
:::

::: quiz Why must `pop` swap with the *smaller* child?
- [ ] To keep the heap balanced
- [x] Because swapping with the larger one would put a bigger value above a smaller one, breaking the property the walk exists to restore
- [ ] To make the walk terminate
- [ ] Because the smaller child is always on the left

Swapping with the larger child gives a structure that is still a tree and no longer a heap.
:::

::: quiz A node can be pushed more than once. What does this implementation do about it?
- [ ] Finds the old entry and lowers it
- [ ] Keeps a map from node to heap position
- [x] Leaves the stale copy in and skips it when it surfaces, at the cost of sizing the heap by edges rather than nodes
- [ ] Prevents it by marking nodes as queued

One comparison instead of an indexable heap, paid for in memory.
:::

::: quiz The heap beat the scan 116× on a sparse graph and 1.63× on a dense one. Why?
- [ ] The dense graph does not fit in cache
- [x] When $m$ is near $n^2$ the two are the same order, and the heap pays an extra $\log n$ while the scan's inner loop is a flat array walk
- [ ] The scan is wrong on dense graphs
- [ ] The heap's memory use dominates

"Use a heap" is advice about sparse graphs. It is nearly always right, and knowing why tells you when it is not.
:::

## Predict

::: quiz Edges `0→1` costing 100, `0→2` costing 1, `2→1` costing 1. In what order are entries popped, and what is `distance[1]`?

- [x] `(0,0)`, `(1,2)`, `(2,1)`, then the stale `(100,1)` is skipped — and `distance[1]` is 2
- [ ] `(0,0)`, `(100,1)`, `(1,2)` — and `distance[1]` is 100
- [ ] `distance[1]` is 101
- [ ] The stale entry overwrites the 2, giving 100

The 100 is pushed first and surfaces last, by which time node 1 is settled at 2. A version that acted on it
instead of skipping it would still report 2, though — the popped distance is never written back into `distance`,
and node 1 has no edges out, so processing the stale entry does nothing at all. What the check saves is the
*work* of walking a settled node's edges again, which is the point the Fix it answer below makes. The step's
"a stale entry is skipped" test pins the distance, which means it would pass with the check removed.
:::

## Fix it

::: quiz This search drops the stale check. What goes wrong, and when?

```zig
const top = h.pop();
const e = graph.edgesFrom(top.node);
for (e.to, e.w) |w, cost| {
    const through = top.distance + cost;
    if (through >= distance[w]) continue;
    distance[w] = through;
    h.push(.{ .distance = through, .node = w });
}
```

- [ ] It gives wrong distances whenever a node is pushed twice
- [x] Nothing, for the distances — the `through >= distance[w]` test still rejects everything a stale entry would offer — but every stale pop re-walks that node's edges, so the work grows with pushes rather than nodes
- [ ] It loops for ever on a cycle
- [ ] It reports unreachable nodes as reachable

Worth being precise about: this one is a performance bug wearing a correctness bug's clothes. The answers stay
right, which is why it survives a test suite that only checks answers.
:::

## Build it

```text
$ cd code/projects/contests/steps/21-dijkstra
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover a worked example, an unreachable node, a stale entry that must not win, zero-weight edges, and
every source of 600 random weighted graphs against relaxing until nothing changes. The heap is tested separately,
including an assertion that its array is *not* sorted.

### Exercise

Count the pops, and the pops that were stale, on graphs of a few shapes. Then build the other version — a heap
you can index into, which lowers an entry in place instead of pushing a duplicate — and measure whether the
bookkeeping it needs costs more than the duplicates it avoids. Predict the answer first.

Then find your own crossover. Hold $n$ fixed and raise the edge count until the scan catches the heap, and
compare that density to the 1.63× row on the page.
