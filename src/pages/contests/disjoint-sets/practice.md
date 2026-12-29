---
title: "Practice: disjoint sets"
description: "Six problems that are all union-find wearing different clothes, with the tests written for you and reference solutions out of sight until you want them."
sidebar: "false"
---

# Practice: disjoint sets

Six problems on stage 2. The structure never changes across them — twenty lines, already written — so the work is
entirely in recognising that a question about groups is in front of you. That recognition is the skill this stage
teaches, and these are written to exercise it rather than the code.

The scaffolds and tests are in `code/projects/contests/steps/12-practice`. Write each function in `problems.zig` and
run `zig build test` after each one.

For all of these: items numbered `0..count`, a list of pairs, and `count` up to 200,000 with 200,000 pairs. Nothing
should allocate.

## The problems

**1. How many groups are left.** After joining every pair, how many separate groups remain? The structure already
counts this; the problem is here first because almost every other one is a variation of it.

**2. The largest group.** How many items are in the biggest group? Note the trap in reading the size array: a size is
only meaningful at a root, so sweeping the whole array and taking the maximum gives the wrong answer unless you check
`parent[i] == i` first.

**3. Redundant pairs.** How many of the pairs arrived when both ends were already in the same group? In a graph this
counts the edges that close a cycle. The order matters: which pairs count as redundant depends on which arrived
first, so this cannot be answered by looking at the final structure.

**4. Pairs still needed.** How many more pairs would it take to put everything in one group? The answer is a
sentence rather than an algorithm once problem 1 is solved — included so that the stage has one problem whose
difficulty is entirely in seeing that.

**5. The moment it connects.** After which pair does everything first become one group? Return the 1-based position,
or nothing if it never happens. The naive answer re-runs problem 1 after every pair, which is $O(m^2)$ and will not
fit; joining as you go and watching the group count is one pass. Careful with the case where a later redundant pair
arrives after the structure is already whole — the answer must not move.

**6. The maximum spanning tree.** The *most* expensive set of connections that still joins everything. The algorithm
is Kruskal with the sort turned around, which is worth doing once because it makes clear that nothing in the
structure cares about the order — only the sort does.

## Before you look

Two of these have an obvious slow version you can cross-check against, and the tests do exactly that. Problem 1 is
checked against repeated sweeps over the pairs until nothing changes, and problem 5 against re-running that count
after every pair. Both are deliberately stupid, which is the point: they have no cleverness in them to be wrong.

Write yours, then stress test it against the slow one the way
[your own cases](/contests/budgets/04-your-own-cases) does, before reading any solution.

<details>
<summary>Reference solutions</summary>

Read these after you have solved each one, or after you are properly stuck.

::: code-group
<<< @/code/projects/contests/steps/12-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/12-practice/src/sets.zig [sets.zig]
<<< @/code/projects/contests/steps/12-practice/src/main.zig [main.zig]
:::

</details>

The test file is the more useful read of the two. Problems 1 and 5 are each checked against their brute force on two
thousand random cases, and problem 3's test uses a repeated pair, the same pair reversed, and an item paired with
itself — three cases that are easy to get wrong and easy to never think of.
