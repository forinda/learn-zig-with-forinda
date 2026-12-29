---
title: "Practice: shortest paths"
description: "Six problems about reading the weights and picking the algorithm, including two that only become shortest-path problems after you change what a node is."
sidebar: "false"
---

# Practice: shortest paths

Six problems on stage 4. The algorithms are written already — `graph.zig`, `heap.zig`, `dijkstra.zig` and
`bellman.zig` are in the step — so the work is reading the weights off the problem and picking what fits, and
then the two moves that turn a shortest-path routine into an answer to something nobody asked as a shortest-path
question.

The scaffolds and tests are in `code/projects/contests/steps/24-practice`. Write each function in `problems.zig`
and run `zig build test` after each one.

## Before you start

For each problem, write down the weights before any code: are they all equal, 0 and 1, non-negative, or can one
subtract? That answer picks the algorithm on its own, and
[the table](/contests/shortest-paths/05-every-pair) is there for the moment it does not.

## The problems

**1. Fewest moves.** An unweighted graph and a target. A queue, and stopping when the target comes off it.

**2. Cheapest route.** The same graph with tolls on the edges, all non-negative. The structure follows from the
weights; the only thing to get right is reporting "no route" rather than returning the unreached marker as if it
were a distance.

**3. The widest route.** Every bridge has a weight limit, and a route's capacity is its **narrowest** bridge.
Find the route from source to target whose narrowest bridge is as wide as possible.

This one is worth the time, because it looks like a different problem and is not. Dijkstra never needed addition
— what it needed is that extending a route cannot improve it, so that settling the best unfinished node is safe.
Widening a route by one more bridge can only hold the width or lower it, which is the same guarantee. So the same
loop works with `+` replaced by `min` and "smallest" replaced by "largest".

The trap is in the plumbing rather than the idea. The heap hands back its smallest entry, so widths have to go in
complemented — and complementing a `u32` and reading it back as a `u64` does not give the value back. The
reference solution names that conversion in a function of its own for exactly this reason, and the cross-check
against relaxing-until-stable is what caught it when it did not.

**4. One edge free.** Cheapest route from source to target, except that one edge of your choosing may be taken
at no cost.

The move here is not a new algorithm; it is a new graph. Make two copies of every node — "freebie unused" and
"freebie spent" — and let each edge appear **three** times: at its real cost within each of the two copies, and at
zero cost from the first copy to the second. Then one ordinary Dijkstra over $2n$ nodes answers it, because the
state the problem added has become part of the node.

The paid edge inside the *second* copy is the one it is tempting to drop, and dropping it quietly changes the
question to "may use one free edge, then must stop". For `0 → 1` costing 100 and `1 → 2` costing 1, that version
spends the freebie on the first edge and then cannot move, so it reports 100 where the answer is 1.

Once you have seen that, you have a general tool. "At most $k$ of something" usually means $k + 1$ copies.

**5. A profitable loop.** Given gains and losses on each move, is there a round trip that leaves you better off
than you started? Negate what you are given and this is a negative cycle, which [step 22](/contests/shortest-paths/04-bellman-ford)
already detects.

Mind the word *any*. Bellman-Ford from one source only relaxes edges that source can reach, so it answers "is
there a profitable loop I can get to", which is a different question. Run it from every node, or add a
super-source with a free edge to all of them — the second is one run instead of $n$, and the usual textbook move.

**6. The furthest-apart pair.** Over every pair of nodes, the largest shortest-path distance. Floyd-Warshall's
shape, and the only care needed is to skip the unreachable pairs rather than let the "no route" marker win the
maximum.

<details>
<summary>Reference solutions</summary>

Read these after you have solved each one, or after you are properly stuck.

::: code-group
<<< @/code/projects/contests/steps/24-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/24-practice/src/dijkstra.zig [dijkstra.zig]
<<< @/code/projects/contests/steps/24-practice/src/bellman.zig [bellman.zig]
:::

</details>

Problem 3 is checked against widening-until-stable on 600 random graphs. Write that comparison for your own
solution before reading the reference: the complement bug above gave answers that were wrong on two nodes out of
seven and perfectly plausible on the other five, and no example you would choose by hand would have shown it.
