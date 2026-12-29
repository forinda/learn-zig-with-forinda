---
title: "Kruskal"
description: "The cheapest way to connect everything: sort the connections, take each one unless it would make a cycle, and check the answer against a second algorithm that shares none of the same ideas."
group: "Disjoint sets"
order: 5
step: 11-kruskal
level: "standard"
---

# Kruskal

Four steps of structure, and here is what it was for. Given a network of possible connections, each with a cost,
find the cheapest set that joins everything — a **minimum spanning tree**.

Kruskal's algorithm is three lines of idea: sort the connections by cost, walk the list, take each one unless its
two ends are already connected. That last test is precisely the question disjoint sets answer.

## The algorithm

<<< @/code/projects/contests/steps/11-kruskal/src/mst.zig#kruskal

The cost is the **sort**, $O(m \log m)$, and then $m$ disjoint-set operations which together cost almost nothing —
which is what [almost constant](/contests/disjoint-sets/04-almost-constant) was establishing. On a million
connections:

```text
$ zig build run -Doptimize=ReleaseFast
200000 items, 1000000 connections

minimum spanning tree weight: 23618172398
took 113.8 ms, of which the sort is nearly all
```

Two details in the implementation are worth naming.

**The early exit.** A tree over `count` items has exactly `count - 1` edges, so once that many are taken the rest of
the sorted list cannot help. On a dense graph this skips most of the work.

**The null.** A graph in several pieces has no spanning tree at all, and returning a weight anyway would be a wrong
answer dressed as a right one. The count of edges taken is what distinguishes the two cases.

## Why it is correct

The short argument: consider the cheapest edge that crosses between any two parts of the eventual tree. Some
minimum spanning tree must contain it — if one did not, adding it would create a cycle, and removing any other edge
of that cycle crossing the same divide gives a tree no more expensive. Kruskal takes edges in cost order, so every
edge it takes is the cheapest one crossing the divide it crosses at the moment it is taken.

That is the cut property, and it is worth having seen. But an argument you half-remember is not evidence, which is
what the next section is for.

## Checking it against something else

The most useful habit from [your own cases](/contests/budgets/04-your-own-cases) applies here, and this is the
clearest example of it on the whole track. There is a second algorithm for the same problem that shares none of
Kruskal's machinery:

<<< @/code/projects/contests/steps/11-kruskal/src/mst.zig#prim

Prim's algorithm grows one tree outward from a single item, repeatedly taking the cheapest edge that leaves it. No
sorting. No disjoint sets. Written this way it is $O(nm)$ and useless for a real input — which is fine, because its
job is to disagree.

<<< @/code/projects/contests/steps/11-kruskal/src/mst.zig#cross

A thousand random graphs, including disconnected ones and negative weights, and the two agree on every one. Two
algorithms with nothing in common arriving at the same number is much stronger evidence than either of them passing
examples you chose.

Two details that make that test real rather than decorative. **Prim runs first**, because Kruskal sorts the edge
list in place and Prim reads it as given. And the test counts how many of the thousand graphs were actually
connected, asserting it is over a hundred — otherwise a generator that happened to produce only disconnected graphs
would make the test pass while checking that `null == null`.

## In the project

The run also does the nine-item graph from the textbooks, both ways:

<<< @/code/projects/contests/steps/11-kruskal/src/main.zig#small

```text
nine-item graph: Kruskal 37, Prim 37, agree: yes
```

The other tests cover the edges that get skipped: a self-loop with a weight of -100, which can never be taken
because both its ends are already connected, and the same edge listed twice.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/11-kruskal/src/mst.zig [mst.zig]
<<< @/code/projects/contests/steps/11-kruskal/src/sets.zig [sets.zig]
<<< @/code/projects/contests/steps/11-kruskal/src/main.zig [main.zig]
:::

Stage 2 ends here. [Practice: disjoint sets](/contests/disjoint-sets/practice) has six more problems on this stage's
technique, with the tests written and the solutions out of sight until you want them.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/disjoint-sets/05-kruskal) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
