---
title: "What gets through"
description: "Check your understanding of the residual edge, why the algorithm never has to recognise its own mistakes, and what measuring the famous bad case actually showed."
group: "Flows and matching"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 25-what-gets-through
competency: "I can compute a maximum flow and read off its minimum cut"
---

# What gets through

**Read first:** [What gets through](/contests/flows/01-what-gets-through) in Contests. This lesson checks you
understood it.

## Recall

::: quiz What does sending flow along a residual edge mean?
- [ ] Finding a shorter route
- [x] Cancelling flow that was sent the other way, which undoes an earlier choice
- [ ] Marking an edge as used
- [ ] Reversing the whole network

And the algorithm never has to notice it made a mistake: the cancelling route is just another route with spare
capacity.
:::

::: quiz Why are edges stored in pairs?
- [ ] To halve the memory
- [x] So an edge and its residual are `i` and `i ^ 1`, and finding one from the other is a single xor
- [ ] Because each edge is traversed twice
- [ ] To keep the adjacency list sorted

No map, no back-pointer, no extra field.
:::

::: quiz The bound is $O(E \cdot F)$ where $F$ is the flow's value. Why is that unusual?
- [ ] Because $F$ is hard to compute
- [x] Because the capacities are the input's *values*, not its size — five edges can carry a billion
- [ ] Because $E$ already counts the edges
- [ ] Because it ignores the node count

A bound that depends on how big the numbers are, rather than how many there are, is a bound you cannot read off
the input's shape.
:::

::: quiz The four-node graph with capacities of 2,000 took 4 searches, not 4,000 — across all 120 edge
orderings. Why?
- [ ] The capacities were too small to show it
- [x] A depth-first search pushes its route's whole bottleneck, which saturates this shape in a few goes; the
  famous bad case needs an adversary choosing each path
- [ ] The implementation skips saturated edges
- [ ] Edge order does not affect the search

The page had the pathological claim in it before this was measured. The measurement removed it.
:::

## Predict

::: quiz A network has `0→1` and `0→2` at capacity 1, `1→2` at capacity 1, and `1→3`, `2→3` at capacity 1. What
is the maximum flow, and what does the middle edge carry at the end?

- [x] 2, and the middle edge carries 0 — whatever was pushed through it got cancelled
- [ ] 1, because the middle edge blocks the second route
- [ ] 2, and the middle edge carries 1
- [ ] 3, one unit per route out of the source

The source only has 2 units of capacity leaving it, so 2 is the ceiling, and the residual is what reaches it.
:::

## Fix it

::: quiz This `augment` finds routes and pushes along them, but reports a flow that is too small. What is
missing?

```zig
pub fn augment(net: Network, at: u32, sink: u32, limit: i64, seen: []bool) i64 {
    if (at == sink) return limit;
    seen[at] = true;
    var i = net.head[at];
    while (i >= 0) : (i = net.next[@intCast(i)]) {
        const e: usize = @intCast(i);
        if (seen[net.to[e]] or net.capacity[e] <= 0) continue;
        const pushed = augment(net, net.to[e], sink, @min(limit, net.capacity[e]), seen);
        if (pushed > 0) return pushed;
    }
    return 0;
}
```

- [ ] `seen` should not be set for the source
- [x] It never calls `net.push` — the route is found and its bottleneck returned, but no capacity is ever spent,
  so the next search finds the same route again
- [ ] The limit should be the edge's capacity, not the minimum
- [ ] It should search the residual edges separately

It would loop for ever rather than report too little, which is worse: the first symptom is a hang, not a wrong
number.
:::

## Build it

```text
$ cd code/projects/contests/steps/25-what-gets-through
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover a worked example, the cancelling shape, an unreachable sink, flow conservation at every middle
node, and 400 random networks against the cheapest of all $2^7$ splits.

### Exercise

Record where the flow actually went: after the run, read each forward edge's residual to recover what it
carries, and check by hand on the four-node example that the numbers describe real routes.

Then try to build the bad case the bound allows. Design a network where depth-first augmenting really does need
a number of searches proportional to a capacity, not to the size — and when you have one, say what it is about
the shape that forces it. If you cannot, that is a result too: write down why the full-bottleneck push makes it
hard.
