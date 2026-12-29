---
title: "Seeing the network"
description: "Check your understanding of the four modelling moves, why every one of them produces a capacity, and what Menger's theorem needs before it applies."
group: "Flows and matching"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 29-modelling
competency: "I can model a matching problem as a flow"
---

# Seeing the network

**Read first:** [Seeing the network](/contests/flows/05-modelling) in Contests. This lesson checks you understood
it.

## Recall

::: quiz A problem limits how much one node can pass. What do you do?
- [ ] Lower the capacity of its edges
- [x] Split it into an in-half and an out-half joined by one edge of that capacity
- [ ] Remove it and reconnect its neighbours
- [ ] Add it to the cut

A flow network limits edges, so a limit on a node has to become an edge before it can be stated at all.
:::

::: quiz Why is "every demand met" the same question as "is every edge into the super sink full"?
- [ ] Because the super sink has no other edges
- [x] Because each real sink's edge to the super sink has that sink's demand as its capacity, so filling it is
  exactly meeting that demand
- [ ] Because the flow is maximum
- [ ] Because demands are always whole numbers

The construction is what makes the two questions identical; nothing has to be checked separately.
:::

::: quiz What do all six rows of the page's table have in common in their right-hand column?
- [ ] They all add nodes
- [x] Every one of them is a capacity — the only kind of limit a flow network can state
- [ ] They all preserve the node count
- [ ] They all need the min cut

Which is why a limit that refuses to become a capacity is the signal to stop modelling this as a flow.
:::

::: quiz Why does the node-split test exclude a direct source-to-sink edge?
- [ ] To keep the graphs small
- [x] Because no set of the *other* nodes can separate two nodes joined directly, so Menger's bound it is
  checked against does not apply
- [ ] Because the split would double-count it
- [ ] Because the capacity would be infinite

That is the theorem's precondition. Leaving it out is what made the test fail the first time it ran.
:::

## Predict

::: quiz A graph has three routes from 0 to 3, all passing through node 1. Every edge has capacity 10, and node
1 may pass 2. What does the maximum flow come to, and what would it be without the split?

- [x] 2 with the split, 10 without it
- [ ] 2 either way, since the routes share node 1
- [ ] 10 either way, since the edges all carry 10
- [ ] 30, one route at a time

Without the split there is no edge anywhere expressing node 1's limit, so the limit simply is not in the model.
:::

## Fix it

::: quiz This models a node limit by splitting, and the limit has no effect. What is wrong?

```zig
pub fn splitNode(net: *Network, v: u32, n: u32, limit: i64) void {
    net.add(v, v + n, limit);
}

pub fn splitEdge(net: *Network, from: u32, to: u32, n: u32, cap: i64) void {
    net.add(from, to, cap);
}
```

- [ ] `splitNode` should use capacity `limit * 2`
- [x] `splitEdge` joins the in-halves directly, so the flow never crosses the limiting edge — it must leave
  `from + n` and arrive at `to`
- [ ] The split edge should point from `v + n` to `v`
- [ ] `n` should be the edge count, not the node count

The halves exist and the limiting edge exists; nothing routes through it. The network is built, correct-looking,
and answers the unsplit question.
:::

## Build it

```text
$ cd code/projects/contests/steps/29-modelling
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover a node limit binding where an edge limit would not, the same graph unsplit, supply and demand
met and unmet, and 400 random graphs checked against Menger's theorem over all $2^5$ node subsets.

### Exercise

Build move 3 properly. Take a graph where a route may use at most two "special" edges, make three copies of
every node, and check the answer against a brute force that tries every route and counts its special edges.

Then take a problem apart before writing any code. "Each of $n$ people must be given one of $m$ shifts, no shift
has more than three people, and some people cannot work some shifts." Write down, in one line each: what a node
is, what an edge is, and which capacity carries each of the three constraints. Then build it and test it against
a brute force over small cases — the modelling is the exercise, and the code should follow from it in a few
minutes.

## Stretch

Five steps, and the stage that nothing depends on. These three are about knowing when it is worth reaching for.

- **Make the bound bite.** Step 25 measured that the four-node example takes 4 searches, not 4,000, across every
  edge ordering. Build a family of graphs where depth-first augmenting genuinely needs a number of searches that
  grows with a capacity rather than with the size. Then run Edmonds-Karp on the same family, and show its search
  count does not move. If your family resists, say exactly what about the full-bottleneck push defeats it — that
  is a real finding, not a failure.
- **Find the cut that explains a real constraint.** Take a supply problem with ten warehouses and ten shops,
  deliberately make it infeasible, and use the cut to say which warehouses and which shops are at fault. Then
  change one capacity to make it feasible, and check the cut's cost rose by exactly what you added. A cut that
  does not move when you relax a binding constraint means you relaxed the wrong one.
- **Weigh the stage against the table.** Flows cost $O(V E^2)$ and a matching on 2,000 nodes took 2.5 ms. Work
  out which of this stage's problems you could solve another way, and how much slower that way would be: fewest
  edges to disconnect two nodes, the largest matching, the smallest covering set. For at least one of them the
  answer is "there is no reasonable other way", and finding which is the point of the exercise.
