---
title: "Practice: problems and budgets"
description: "Six problems on choosing an approach from the constraints, with the tests written for you and reference solutions out of sight until you want them."
sidebar: "false"
---

# Practice: problems and budgets

Six problems on stage 1. Each one has a naive solution that is correct and too slow, and the constraints are chosen
so that working out which approach fits is the actual task.

These are written for this site. Work out the budget before writing anything — that is the habit the stage is for.

The scaffolds and tests are in `code/projects/contests/steps/06-practice`. Write each function in `problems.zig` and
run `zig build test` after each one. The tests are the statements: they fix the signature, the edge cases and the
hand-worked answers, so a passing test means you have actually solved the stated problem.

## How to work

Start by writing down the budget. For every problem below, `n ≤ 200000` and the limit is one second, so you have
roughly $10^8$ operations and anything $O(n^2)$ is out by two orders of magnitude.

Then, before you look at a reference solution, stress test yours against the obvious one, the way
[your own cases](/contests/budgets/04-your-own-cases) does. Two of the problems ship with a brute force for exactly
that purpose.

## The problems

**1. Pairs that sum to a target.** Given `xs` and `target`, count the pairs `i < j` with `xs[i] + xs[j] == target`.
Repeated values make this harder than it looks: `{2, 2, 2, 2}` with target 4 has six pairs, not one. Sorting and
walking inwards from both ends fits; be careful with runs of equal values at both ends at once.

**2. The largest gap.** The largest difference between neighbours once the values are in order. Note the trap:
"neighbours" means in sorted order, not in input order. A slice of fewer than two values has no gap — decide what to
return and write the test first.

**3. The longest run.** The longest stretch of one repeated value, **in input order**. This one is $O(n)$ and needs
no sorting; it is here so that the stage has one problem where the budget rules nothing out and the only difficulty
is the edge cases.

**4. How many different values.** Count the distinct values in the slice. Sorting makes it one pass afterwards.

**5. The k-th smallest.** Counting from 1. Return nothing when `k` is 0 or past the end — the test insists, because
this is where off-by-one errors live.

**6. The smallest pair sum.** The smallest sum of any two different elements. This needs only the two smallest
values, so one pass does it; sorting also fits and is easier to get right. Try the one-pass version and stress test
it — getting the two-smallest update wrong is easy, and the brute force will tell you.

## What the solutions do

Each reference solution takes a **mutable** slice where sorting helps. A contest solution may destroy its input, and
saying so in the signature is better than copying out of tidiness and paying for the copy.

<details>
<summary>Reference solutions</summary>

Read these after you have solved each one, or after you are properly stuck on it. The two cross-checked against a
brute force are the ones where a subtle version is tempting.

::: code-group
<<< @/code/projects/contests/steps/06-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/06-practice/src/main.zig [main.zig]
:::

</details>

The test file is worth reading even if you solve everything: problems 1 and 6 are checked against their brute force
on three thousand random cases each, which is the stage's last lesson applied to the stage's own problems.
