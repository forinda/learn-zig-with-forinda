---
title: "Kruskal"
description: "Check your understanding of building a minimum spanning tree with disjoint sets, why the sort dominates the cost, and why a second algorithm is stronger evidence than more examples."
group: "Disjoint sets"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 11-kruskal
competency: "I can build a minimum spanning tree with Kruskal"
---

# Kruskal

**Read first:** [Kruskal](/contests/disjoint-sets/05-kruskal) in Contests. This lesson checks you understood it.

## Recall

::: quiz Where does Kruskal's time actually go?
- [ ] The disjoint-set operations
- [x] The sort — the $m$ disjoint-set operations after it cost almost nothing
- [ ] Building the edge list
- [ ] Checking whether the graph is connected

$O(m \log m)$ for the sort, then $m$ operations at an almost-constant cost each. That is the previous page's result
being spent.
:::

::: quiz Why does the loop stop once `count - 1` edges have been taken?
- [ ] To avoid overflowing the weight total
- [x] A tree over `count` items has exactly that many edges, so no later edge can be part of the answer
- [ ] Because the remaining edges are all redundant by weight
- [ ] To keep the disjoint-set structure shallow

On a dense graph this skips most of the sorted list.
:::

::: quiz Why does the function return null for a graph in several pieces?
- [ ] Because the weight would overflow
- [ ] Because disjoint sets cannot represent it
- [x] Because there is no spanning tree, and returning a weight anyway would be a wrong answer dressed as a right one
- [ ] Because Prim would also fail

The count of edges taken is what tells the two cases apart.
:::

::: quiz Why run Prim **before** Kruskal in the cross-check?
- [ ] Prim is faster on small graphs
- [x] Kruskal sorts the edge list in place, and Prim reads the edges as it is given them
- [ ] To warm the cache
- [ ] Because Prim needs the edges in weight order

Running them the other way round would still pass, while comparing Prim-on-sorted-edges against Kruskal — a weaker
test than it looks.
:::

## Predict

::: quiz The cross-check generates a thousand random graphs and asserts the two algorithms agree. It also asserts
`connected_cases > 100`. What is that second assertion protecting against?

- [x] A generator that mostly produces disconnected graphs, making the test pass by comparing `null` with `null`
- [ ] Graphs with negative weights, which Prim cannot handle
- [ ] Running out of edge slots in the fixed array
- [ ] Duplicate edges being counted twice

A test that passes while checking almost nothing is the failure mode that matters, because it reports success.
:::

## Fix it

::: quiz This Kruskal is given a graph in two pieces and returns a number instead of null. What is wrong?

```zig
for (edges) |e| {
    if (s.connected(e.a, e.b)) continue;
    s.join(e.a, e.b);
    total += e.weight;
}
return total;
```

- [ ] It takes edges in the wrong order
- [ ] It should check `connected` after joining
- [x] It never counts how many edges it took, so it cannot tell a spanning tree from a forest and returns the weight
  of whatever it managed to connect
- [ ] It needs the early exit to be correct

It is correct on every connected graph, which is exactly what hand-written examples look like. The returned number
is the weight of a minimum spanning *forest* — a real quantity, and not the one that was asked for.
:::

## Build it

```text
$ cd code/projects/contests/steps/11-kruskal
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover a hand-worked three-item graph, the same graph with the expensive edge listed first, a disconnected
graph, a self-loop weighted -100, a duplicated edge, and a thousand random graphs cross-checked against Prim.

### Exercise

Return the edges of the tree, not just its weight, and write a test asserting there are `count - 1` of them and that
they connect everything — checked with a fresh disjoint-set structure rather than by trusting the first one.

Then make the graph dense: 2,000 items and every pair connected, about two million edges. Time it with and without
the early exit, and report what the exit saves.

## Stretch

Stage 2 is twenty lines of structure and five pages of why. These three push on what it rests on.

- **Make the structure the bottleneck.** Kruskal is sort-dominated, so the stage's own payoff never stresses what
  the stage built. Find a problem where it does: process a million operations that interleave joins and questions in
  an order you cannot sort away, and time the structure alone. Compare it against the sort time from this step and
  report the ratio — that number is why union-find rarely appears in a complexity analysis.
- **Break Kruskal with ties.** Give every edge the same weight and check Kruskal against Prim on a few thousand such
  graphs. The minimum spanning tree is no longer unique, but its *weight* still is. Confirm that the weights agree
  while the chosen edge sets do not, and then work out what that means for any test you write that compares edge
  sets instead of weights.
- **Add deletion, or prove you cannot.** Every operation in this stage merges. Try to add a `split` that undoes the
  last join, and find out where path compression defeats you — the paths it rewrote no longer record which join put
  them there. Then look up "union-find with rollback", which solves it by giving something up. Say in one sentence
  what that is.
