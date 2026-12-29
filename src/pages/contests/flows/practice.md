---
title: "Practice: flows and matching"
description: "Six problems on recognising a flow, four of which are not phrased as flow problems: disjoint routes, placing pieces on a grid, covering lines, and jobs against deadlines."
sidebar: "false"
---

# Practice: flows and matching

Six problems on stage 5. The algorithms are written — `flow.zig`, `karp.zig`, `cut.zig`, `matching.zig` and
`model.zig` are all in the step — so every problem here is about the step before them: deciding what the nodes
are, what the edges are, and which constraint becomes which capacity.

**Four of the six are not phrased as flow problems at all.** That is the stage's real difficulty, and the reason
this page is worth more than the five before it.

The scaffolds and tests are in `code/projects/contests/steps/30-practice`. Write each function in `problems.zig`
and run `zig build test` after each one.

## Before you start

For each problem, write down three lines before any code:

1. What is a node?
2. What is an edge?
3. Which capacity carries which constraint?

If you cannot fill in the third line for some constraint of the problem, you have found either a modelling move
you have not thought of yet or a problem that is not a flow. Both are worth knowing before you start typing.

## The problems

**1. Flow and cut together.** The maximum flow, and the cut that proves it is maximum. Mostly plumbing — the
one thing to get right is keeping the original capacities, since the flow spends the network's own.

**2. Routes sharing no edge.** The most routes from source to sink that share no edge. Capacity 1 on every edge,
and the maximum flow is the answer: a unit of flow is a route, and capacity 1 is exactly "no two routes share
this".

**3. Routes sharing no node.** The same question, stricter. Needs the split from
[step 29](/contests/flows/05-modelling): capacity 1 on the edge inside each node is what stops two routes
meeting there.

Worth doing both and comparing. The test builds a graph where two routes share no edge but both pass through
one node, so the two answers differ — if yours agree on that graph, one of the two models is wrong.

**4. Placing pieces on a grid.** A grid of allowed cells; place as many pieces as possible with at most one per
row and one per column.

This is a matching and nothing more: rows on the left, columns on the right, an allowed cell is a pair. "At most
one per row" is what a matching *means*, so once you have seen it there is no modelling left to do. Seeing it is
the whole problem.

**5. The fewest lines covering every cell.** The fewest rows and columns that together touch every allowed cell.
By König's theorem this equals the answer to problem 4 — so write it as the matching plus the cover
construction, and you get two answers from one algorithm.

**6. Jobs against deadlines.** Job $i$ needs `work[i]` units of time and must be finished by `due[i]`. One
machine does one unit per slot. Can everything be done in time?

Jobs on the left, time slots on the right. Source to each job with its work as the capacity; each job to every
slot before its deadline at capacity 1; each slot to the sink at capacity 1. Two constraints, two capacities:
"one unit per slot" is the slot-to-sink edge, and "finished by the deadline" is *which slots a job connects to
at all*.

The second of those is the move worth learning. A constraint can be expressed by which edges exist, not only by
what they carry.

<details>
<summary>Reference solutions</summary>

Read these after you have solved each one, or after you are properly stuck.

::: code-group
<<< @/code/projects/contests/steps/30-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/30-practice/src/model.zig [model.zig]
<<< @/code/projects/contests/steps/30-practice/src/matching.zig [matching.zig]
:::

</details>

Problem 6 is checked against filling the slots by earliest deadline, which is correct for this problem and is a
completely different algorithm — no flow network, no augmenting path, 500 random cases. That is the comparison
worth writing for your own version too: a second flow implementation would share any error in the model, and the
model is the only part of this page you are actually writing.
