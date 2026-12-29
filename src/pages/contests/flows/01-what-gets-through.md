---
title: "What gets through"
description: "Augmenting paths and the residual edge that lets an early choice be taken back, plus a bound that mentions the capacities and a measurement showing it is harder to trigger than the textbook suggests."
group: "Flows and matching"
order: 1
step: 25-what-gets-through
level: "warm-up"
---

# What gets through

**This stage is the one you can skip.** Nothing after it depends on flows: dynamic programming, numbers,
strings, geometry and games all stand on their own. It is here because the problems it solves look like nothing
else, and because recognising one is most of the work.

A network of pipes with capacities. Push as much as possible from a source to a sink, with nothing created or
destroyed in between.

## The obvious plan, and why it fails

Find a route with spare capacity, push as much as it allows, repeat. That plan is wrong on its own: an early
choice can block a better one, and there is no way to take it back.

```text
0 -> 1 (1)    0 -> 2 (1)
1 -> 2 (1)    1 -> 3 (1)    2 -> 3 (1)
```

Push one unit along `0 → 1 → 2 → 3` and every edge of it is full. Nothing else gets through, and the answer
comes out as 1 when it should be 2.

## The residual edge

Alongside every edge, keep one pointing the other way, carrying however much has been pushed. Sending flow
backwards along it **cancels** flow sent forwards.

<<< @/code/projects/contests/steps/25-what-gets-through/src/flow.zig#network

Edges are stored in pairs, so `i ^ 1` finds an edge's partner — one xor, no bookkeeping.

<<< @/code/projects/contests/steps/25-what-gets-through/src/flow.zig#augment

```text
$ zig build run -Doptimize=ReleaseFast
the shape that needs a residual edge: 2 gets through
  the middle edge now carries 0, and its residual 1
  so the early choice was taken back, without ever being recognised as a mistake
```

That last line is the point. The algorithm never notices it made a mistake and never undoes one. The cancelling
route is just another route with spare capacity — the residual edge turns "undo the bad choice" into "find
another path", which the same loop already does.

## A bound with capacities in it

Each search costs $O(E)$ and each pushes at least one unit, so the cost is $O(E \cdot F)$ where $F$ is the
flow's **value**. That is a strange thing for a bound to depend on: the capacities are the input's values, not
its size. Five edges can carry a billion.

The textbook warning is that a graph like the one above, with capacities of a billion and a single unit in the
middle, could take a billion searches. So I tried it:

<<< @/code/projects/contests/steps/25-what-gets-through/src/main.zig#unit

```text
the same shape with capacities of 2000 instead of 1
  4000 gets through, and the worst of all 120 edge orderings takes 4 searches
  not the 4000 the O(E*F) bound allows: each search pushes its route's whole bottleneck,
  so this shape saturates in a handful of goes however the edges are ordered.
```

**Four searches, not four thousand** — and that is the worst of all 120 orderings of the five edges, not a
lucky one. The reason is that a depth-first search pushes its route's whole bottleneck, which saturates this
shape almost immediately. The famous bad case needs an adversary choosing each augmenting path, not merely an
unlucky edge order.

I had written the pathological claim into this page before measuring it, and the measurement is what removed it.
The bound is still real; what is not real is being able to look at a graph and know whether you are in the bad
case. [The next step](/contests/flows/02-edmonds-karp) removes the capacities from the bound instead of
reasoning about them.

## In the project

The exhaustive test runs 400 random networks against the smallest total capacity crossing any split that
separates source from sink — all $2^7$ of them. That is max-flow min-cut used as an independent answer before
[step 27](/contests/flows/03-min-cut) proves it, which is the only honest order: a cross-check against another
flow implementation would share any error in the idea.

There is also a conservation test: for every node in between, what flows in equals what flows out, read off the
residuals rather than tracked separately.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/25-what-gets-through/src/flow.zig [flow.zig]
<<< @/code/projects/contests/steps/25-what-gets-through/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/flows/01-what-gets-through) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
