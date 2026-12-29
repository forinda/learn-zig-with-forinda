---
title: "Negative weights"
description: "Check your understanding of why n-1 rounds suffice, what the nth round proves, and why the witness must be stepped back n times before the cycle can be walked."
group: "Shortest paths"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 22-bellman-ford
competency: "I can detect a negative cycle"
---

# Negative weights

**Read first:** [Negative weights](/contests/shortest-paths/04-bellman-ford) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why $n - 1$ rounds and not some other number?
- [ ] Because each round fixes one node
- [x] Because a shortest path visits at most $n$ nodes, so it has at most $n - 1$ edges, and the $k$th round
  settles every shortest path of $k$ edges or fewer
- [ ] Because the graph has at most $n - 1$ cycles
- [ ] Because it matches Dijkstra's heap depth

It is a bound on the number of edges in a path, not on anything about the graph's size otherwise.
:::

::: quiz What does it mean if an $n$th round still improves something?
- [ ] The implementation has a bug
- [ ] The graph is disconnected
- [x] No shortest path exists: some route can be repeated to get cheaper for ever
- [ ] One more round is needed

That is the definition of a reachable negative cycle, and it is the question Dijkstra cannot ask.
:::

::: quiz Why does `findNegativeCycle` start every distance at 0 instead of one source at 0?
- [ ] To avoid overflow
- [x] It makes every node a source at once, so a cycle anywhere in the graph is found, not only one the source
  can reach
- [ ] Because the distances are not used afterwards
- [ ] To make the first round cheaper

The two functions answer different questions, and the starting state is where the difference lives.
:::

::: quiz Why step back $n$ times along the predecessors before walking the cycle?
- [ ] To reach the lowest-numbered node of the cycle
- [x] Because the round-$n$ witness may only be reachable from the cycle, and $n$ steps cannot stay on a path of
  fewer than $n$ nodes, so they must end inside it
- [ ] To undo the last round's relaxations
- [ ] Because the predecessor array is one-indexed

Without it, the walk can start on the tail leading into the cycle and never close.
:::

## Predict

::: quiz Edges `0→1` costing 4, `2→3` costing −5, `3→2` costing −5. The source is 0. What does `bellmanFord`
return?

- [x] A round count — the cycle between 2 and 3 is negative but nothing from 0 reaches it
- [ ] `null`, because the graph contains a negative cycle
- [ ] A round count, and `distance[2]` is −5
- [ ] It loops for ever

The function reports cycles *reachable from the source*. `distance[2]` stays at the unreached marker, and the
step tests exactly this case.
:::

## Fix it

::: quiz This detection runs the rounds correctly and never reports a cycle. What is wrong?

```zig
for (0..count - 1) |_| {
    for (edges) |e| {
        if (distance[e.from] == unreached) continue;
        const through = distance[e.from] + e.weight;
        if (through < distance[e.to]) distance[e.to] = through;
    }
}
return;
```

- [ ] It should run `count` rounds, not `count - 1`
- [x] There is no round $n$ — the rounds settle the distances but nothing afterwards asks whether another round
  would still improve something
- [ ] It must track predecessors
- [ ] `unreached` should be `maxInt(i64)`

On every graph without a negative cycle this is correct and indistinguishable from the real thing, which is why
the bug ships: the tests that catch it are the ones with a negative cycle in them.
:::

## Build it

```text
$ cd code/projects/contests/steps/22-bellman-ford
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The exhaustive test checks the verdict against an independent method — relax well past $n$ rounds and see
whether anything still moves — on 1,500 random graphs with weights from −8 to 12.

### Exercise

Build the graph that needs every round: $n$ nodes in a line, with the edges presented in the order that moves the
answer forward by exactly one node per sweep. Confirm the round count is $n - 1$ rather than the 17 the page
measured, and time it.

Then use the detector for something that is not a graph problem. Given exchange rates between currencies, a
profitable cycle of trades is a negative cycle once the rates are turned into weights — work out what function of
the rate the weight has to be, and why a product becomes a sum under it.
