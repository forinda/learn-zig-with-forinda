---
title: "The minimum cut"
description: "Check your understanding of why the residual-reachable set is a minimum cut, which array its cost must read, and why the flow never enumerates a split."
group: "Flows and matching"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 27-min-cut
competency: "I can compute a maximum flow and read off its minimum cut"
---

# The minimum cut

**Read first:** [The minimum cut](/contests/flows/03-min-cut) in Contests. This lesson checks you understood it.

## Recall

::: quiz After a maximum flow, which nodes form the minimum cut's near side?
- [ ] The nodes the flow passes through
- [x] The nodes reachable from the source along edges that still have spare capacity
- [ ] The nodes closer to the source than to the sink
- [ ] Half the nodes, by capacity

One search over the residual network, after the flow is finished.
:::

::: quiz Why must `cutCost` read the **original** capacities rather than the network's current ones?
- [ ] Because residual edges have negative capacity
- [x] Because the flow has spent them: an edge that was 7 and is now 0 still costs 7 to cut
- [ ] Because the originals are sorted
- [ ] Because the current ones include the residuals

Reading the spent capacities gives a cut of zero, which looks like a bug in the flow rather than in the cut.
:::

::: quiz Why is the sink never on the near side of a finished flow?
- [ ] Because the search starts at the source
- [x] Because if it were reachable along edges with spare capacity, there would be another augmenting path and
  the flow would not be maximum
- [ ] Because the sink has no outgoing edges
- [ ] Because its capacity is zero

That equivalence is the proof's second half: "no augmenting path" and "the sink is unreachable in the residual"
are the same statement.
:::

::: quiz The flow found a cut over 3,000 nodes in about a second. How many splits would enumerating them mean?
- [ ] 3,000
- [ ] About 9 million
- [x] $2^{2998}$ — the flow never enumerates a split, it reads one off
- [ ] 24,000, one per edge

At twelve nodes the brute force is merely 110× slower. The exponent is the point, not the ratio.
:::

## Predict

::: quiz A network's maximum flow is 14 and its near side is `{source, a, b}`. What is the total capacity of the
edges from `{a, b}` to the far side?

- [x] 14 — equal to the flow, because every edge leaving the near side is saturated
- [ ] More than 14, since some edges are not full
- [ ] Less than 14, since residuals carry some of it
- [ ] It cannot be determined without the capacities

If any such edge had spare capacity its far end would be reachable, and would be on the near side.
:::

## Fix it

::: quiz This `cutCost` counts every crossing edge, including residuals, and returns roughly twice the flow.
What is the fix?

```zig
for (0..net.len) |e| {
    const from = net.to[e ^ 1];
    if (near[from] and !near[net.to[e]]) total += original[e];
}
```

- [ ] Use `net.capacity[e]` instead of `original[e]`
- [x] Skip the odd indices — a residual is not an edge of the original network, and cutting it means nothing
- [ ] Check `!near[from] and near[net.to[e]]` instead
- [ ] Divide the total by two

The residual of an edge entering the near side crosses in the other direction, so it gets counted as if it were
a pipe someone could use.
:::

## Build it

```text
$ cd code/projects/contests/steps/27-min-cut
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Two exhaustive tests: 500 networks where the cut must equal the flow and be no worse than all $2^7$ splits, and
300 where every edge leaving the near side must be saturated and every edge entering it must carry nothing.

### Exercise

Use the cut as an answer rather than a check. Give every edge capacity 1 and the minimum cut becomes the fewest
edges whose removal disconnects source from sink — write that function, and test it against removing every
subset of edges on small graphs.

Then find out whether the cut is unique. Build a network with two different minimum cuts of the same cost, and
check which one the residual search returns. Then work out, from the construction, whether it always returns the
one nearest the source or the one nearest the sink — and say which, before you measure it.
