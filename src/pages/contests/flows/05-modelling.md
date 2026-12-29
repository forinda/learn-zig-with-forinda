---
title: "Seeing the network"
description: "Four moves that turn a constraint into a capacity: splitting a node, super sources, copies for state, and capacity 1 for pairing. The part that decides whether you solve the problem at all."
group: "Flows and matching"
order: 5
step: 29-modelling
level: "hard"
---

# Seeing the network

The algorithms are finished. What is left is the part that decides whether you solve the problem at all:
recognising the shape.

A flow network can state exactly one kind of limit — a capacity on an edge. Modelling is the work of rewriting
the problem's limits as capacities. Four moves cover most of it, and when a limit refuses to become a capacity,
that is the signal this is not a flow problem.

## Move 1: a limit on a node

A machine that handles 5 jobs. A junction that passes 20 cars. The network limits edges, so **split the node**:
`v_in` and `v_out`, joined by one edge of that capacity. Everything that pointed at `v` points at `v_in`,
everything leaving leaves `v_out`, and the only way across is through the limit.

<<< @/code/projects/contests/steps/29-modelling/src/model.zig#split

```text
$ zig build run -Doptimize=ReleaseFast
a junction that can pass only 2, on a graph whose edges all carry 10
  with the node split in two   2 gets through
  with the node left alone     10 gets through
```

Same graph, same edge capacities. The split is the only difference, and it is the difference between 2 and 10.

## Move 2: many sources, or many sinks

Three warehouses supplying five shops. Add a **super source** joined to every real source with that source's
supply, and a **super sink** every real sink points at with that sink's demand. Then one flow answers it, and
"can every demand be met?" becomes "is every edge into the super sink full?".

<<< @/code/projects/contests/steps/29-modelling/src/model.zig#many

And this is where the cut earns its keep:

<<< @/code/projects/contests/steps/29-modelling/src/main.zig#supply

```text
three warehouses supplying 4 each, two shops demanding 6 and 5
  delivered 9 of 11
  every demand met: no
  the bottleneck, read off the cut: super source->warehouse 1(4) shop 5->super sink(5)
  Shop 4 wants 6 and only warehouse 1 reaches it, so 4 is all it can get.
```

The flow says "9 of 11". The cut says **which** constraint caused it: warehouse 1's supply of 4, against a shop
that only warehouse 1 reaches. A number you can act on rather than a number you can report.

## Move 3: the problem carries a state

"At most $k$ of something" means $k + 1$ copies of every node, with the thing being counted moving you between
copies. The state stops being bookkeeping and becomes part of where you are.

<<< @/code/projects/contests/steps/29-modelling/src/model.zig#states

This is stage 4's one-edge-free trick, and it generalises the same way: a route with at most two refuellings is
three copies, and the answer is the best over all of them at the sink.

## Move 4: pairing things up

Capacity 1 everywhere, and the flow is the matching. That is [step 28](/contests/flows/04-matching) — the move
worth recognising fastest, because it turns up most often and looks least like a flow.

## The whole thing, as a table

| The problem says | Make it |
| --- | --- |
| this node passes at most $k$ | two nodes joined by an edge of capacity $k$ |
| several sources or sinks | a super source and a super sink, one edge each |
| at most $k$ of something | $k + 1$ copies of every node, moving between copies |
| pair these up, one each | capacity 1 everywhere |
| these two must not share an edge | capacity 1 on the edges |
| these two must not share a node | capacity 1 on the split nodes |

Read the right column: every entry is a capacity. That is not a coincidence, it is the whole method. A limit
that cannot be written as one is a limit a flow network cannot express, and noticing that early saves you from
building a network that answers a different question.

## In the project

The node-split test is the one worth reading. It checks the model against **Menger's theorem** — the cheapest
set of nodes whose removal separates source from sink — rather than against another flow. Two different
arguments for the same number, not two copies of the same algorithm.

It also carries a precondition learned the hard way. The first version failed on graphs with a direct
source-to-sink edge, because no set of the *other* nodes can separate two nodes joined directly, so the bound
does not apply. That is Menger's precondition rather than a convenience, and the test now excludes the edge and
says why.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/29-modelling/src/model.zig [model.zig]
<<< @/code/projects/contests/steps/29-modelling/src/main.zig [main.zig]
:::

Stage 5 ends here. [Practice: flows and matching](/contests/flows/practice) has six more problems, four of which
are not phrased as flow problems at all.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/flows/05-modelling) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
