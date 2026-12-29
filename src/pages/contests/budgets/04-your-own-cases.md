---
title: "Your own cases"
description: "Stress testing: running a fast solution against an obviously-correct slow one on thousands of tiny random cases, and letting the disagreement hand you the bug."
group: "Problems and budgets"
order: 4
step: 04-your-own-cases
level: "standard"
---

# Your own cases

The examples in a problem statement are chosen to explain the problem, not to break your solution. They almost never
include the case you got wrong, because the case you got wrong is the one you did not think of — which is also why
writing more examples by hand does not help much. You will write the cases you already have in mind.

There is a way out, and it costs about twenty lines: write a slow solution that is obviously right, then let a
computer look for a case where the two disagree.

## Two solutions, on purpose

The problem: given a list of numbers, find the largest sum of any run of adjacent ones. At least one number must be
taken.

The obvious solution tries every run. It is $O(n^2)$ and it will not pass, which does not matter — its job is to be
right, and nothing else:

<<< @/code/projects/contests/steps/04-your-own-cases/src/solve.zig#brute

The fast one is Kadane's algorithm. The best run ending at this number is either the number alone, or the number
added to the best run ending just before it:

<<< @/code/projects/contests/steps/04-your-own-cases/src/solve.zig#fast

## The version almost everyone writes first

Here is the same idea, written the way it usually comes out the first time:

<<< @/code/projects/contests/steps/04-your-own-cases/src/solve.zig#buggy

Read it next to the correct one. Both running totals start at `0` instead of at the first element, and
`@max(0, ...)` refuses to carry a negative total forward. That is a reasonable-looking choice, and it is wrong: it
allows the **empty run**, which the problem does not. When every number is negative, the answer should be the least
bad single number; this returns 0.

It passes every example you would think to write. `{1, 2, 3}`, `{-1, 5, -1}`, `{4, -1, 4}`, `{2, -5, 7, 1}` — all
correct. The step has a test asserting exactly that, so the point is not rhetorical.

## Let the computer find it

<<< @/code/projects/contests/steps/04-your-own-cases/src/main.zig#stress

Two decisions in there matter more than the loop.

**Tiny lengths.** At most 8. A bug that exists at all almost always shows up in a small case, and a small case is
one you can read and reason about. A failing case of 10,000 numbers tells you nothing.

**Tiny values.** `-3` to `3`. This is the part people get wrong. Drawing from `-1000..1000` would make ties, zeroes
and all-negative runs rare, and this bug needs an all-negative case. A narrow range makes the interesting cases
common.

```text
$ zig build run
stress testing the version that looks right:
  disagreed on { -3 }
  brute force says -3, the fast one says 0
  every number is negative, so the best run is the least bad single number.
  starting the running total at 0 allows the empty run, which the problem does not.

stress testing the corrected version:
  100000 random cases, no disagreement
```

It found a case of **one number**. The smallest failing case there is, handed over in under a second, and
immediately obvious once seen.

## What this is not

It is not a proof. A hundred thousand random small cases say nothing about a case with 200,000 numbers, and nothing
at all about the time limit. A solution can agree with the brute force everywhere and still be too slow.

What it is: a cheap, repeatable way to be wrong less often, which is a different and more achievable goal than being
right.

## In the project

The stress test is itself tested — once that it finds the bug across several seeds, and once that the case it
reports really is a disagreement. A stress test that quietly finds nothing is worse than none, because it reports
success.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/04-your-own-cases/src/solve.zig [solve.zig]
<<< @/code/projects/contests/steps/04-your-own-cases/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/budgets/04-your-own-cases) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
