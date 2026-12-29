---
title: "Edmonds-Karp"
description: "Choosing the augmenting path with a queue instead of a stack removes the capacities from the bound, costs 2.4x on one graph and wins 71x on another."
group: "Flows and matching"
order: 2
step: 26-edmonds-karp
level: "standard"
---

# Edmonds-Karp

The last step ended with a bound that mentions the capacities, and a measurement showing the bad case is hard to
trigger on purpose. Both halves argue for the same fix: stop reasoning about whether your graph is the bad case.

One change does it. **Always augment along the shortest route with spare capacity**, measured in edges — which
is what a breadth-first search finds. The bound becomes $O(V \cdot E^2)$, with no capacity in it anywhere.

## Why it works

Augmenting along a shortest route never shortens any node's distance from the source, and each augmentation
saturates at least one edge on that route. A saturated edge can only come back into play once its distance has
grown, and a distance can grow at most $V$ times. So each edge is saturated $O(V)$ times, giving $O(V \cdot E)$
augmentations of $O(E)$ work each.

Nothing in that argument mentions how large a capacity is — only how many edges there are and how far apart
things can be.

## The search

<<< @/code/projects/contests/steps/26-edmonds-karp/src/karp.zig#search

`came[v]` holds the edge used to reach `v`, so walking back from the sink needs no extra structure: the residual
`e ^ 1` points the way we came, and `net.to[e ^ 1]` is the previous node.

## Where the queue loses

Here is the comparison nobody prints. A layered network, every edge of capacity 1:

<<< @/code/projects/contests/steps/26-edmonds-karp/src/main.zig#against

```text
$ zig build run -Doptimize=ReleaseFast
a layered network 220 wide: 662 nodes, 97460 edges, every capacity 1
  depth-first augmenting       17.92 ms   220 through
  shortest augmenting          43.12 ms   220 through, in 221 searches
  same answer: yes, and the queue is 2.4x the time of the stack
```

**The queue is 2.4× slower.** Both make one search per unit of flow, so it is not buying fewer searches here —
it is paying more for each one. A breadth-first search scans the whole frontier before it reaches the sink,
while a depth-first search dives straight through the three layers. What the queue buys on this graph is the
bound, and the bound is not what makes it finish sooner.

## Where it wins

<<< @/code/projects/contests/steps/26-edmonds-karp/src/main.zig#random

```text
400 nodes, 4800 edges, capacities 1 to 1000
  depth-first augmenting      45.29 ms     3976 through, 3833 searches
  shortest augmenting          0.64 ms     3976 through, 28 searches
  same answer: yes, and the queue is 71x faster, on 137x fewer searches
```

**3,833 searches against 28.** On mixed capacities the route choice is the whole difference: a stack takes
whatever long way it finds first and carries that route's bottleneck, which on a long route is usually small.
The queue takes the shortest route, which tends to have a fatter bottleneck and saturates more per search.

So the honest summary is two sentences. On unit capacities, where every route carries 1 whatever you do,
breadth-first search is pure overhead. On mixed capacities it is 71× — and since you rarely know in advance
which you have, the guarantee is worth the 2.4× you might waste.

## The bound, measured

<<< @/code/projects/contests/steps/26-edmonds-karp/src/main.zig#capacity

```text
the same five-edge graph at three capacities, counting searches
  capacity    depth-first    shortest
        100              2           3
      10000              2           3
    1000000              2           3
  Neither grows. The bound allows it; this graph does not produce it.
```

Worth including precisely because it shows nothing. Scaling the capacities a thousandfold changes neither search
count, on either algorithm. The difference between the two bounds is not that one of them is tight — it is that
$O(V \cdot E^2)$ promises it for every graph and $O(E \cdot F)$ promises it for the ones that behave.

## In the project

The exhaustive test runs 400 random networks three ways: Edmonds-Karp, the depth-first version from step 25, and
the cheapest of all $2^7$ splits. Three independent answers agreeing is much stronger than two.

There is also a test on the search itself rather than the flow: on a graph with a short thin route and a long fat
one, the first push must be the thin one, because the queue finds the shortest route and not the best.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/26-edmonds-karp/src/karp.zig [karp.zig]
<<< @/code/projects/contests/steps/26-edmonds-karp/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/flows/02-edmonds-karp) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
