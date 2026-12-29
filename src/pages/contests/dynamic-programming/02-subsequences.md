---
title: "Subsequences"
description: "The longest increasing subsequence twice: the recurrence at O(n squared), and an O(n log n) algorithm whose array is not the recurrence's table at all."
group: "Dynamic programming"
order: 2
step: 32-subsequences
level: "standard"
---

# Subsequences

Pick numbers out of a list, in order, each larger than the last. How many can you pick?

This family is here for a second lesson: **sometimes the recurrence is not the fastest way to compute the
recurrence's answer.**

## The state, which is the hard part

<<< @/code/projects/contests/steps/32-subsequences/src/lis.zig#recurrence

Read the state carefully: "the longest subsequence that **ends at** index `i`", not "within the first `i`".

Picking the wrong one of those two is the most common way to get stuck on this problem. "Within the first `i`"
sounds more natural and gives you nothing to extend with — to add a number you must know what the last one
*was*. Choosing the state is the design decision; the recurrence follows from it in one line.

## The other algorithm

<<< @/code/projects/contests/steps/32-subsequences/src/lis.zig#patience

`tails[k]` is the smallest value any increasing subsequence of length `k + 1` can end with. That array is sorted
— a longer subsequence cannot end lower than a shorter one — so each new value is placed by binary search.

**What it is not is a table of the recurrence's answers.** Here are both, on the same list:

```text
$ zig build run -Doptimize=ReleaseFast
on 3 1 4 1 5 9 2 6, the two things each algorithm keeps
  list:                   3  1  4  1  5  9  2  6
  longest ending here:    1  1  2  1  3  4  2  4
  smallest tails:         1  2  5  6
  answer 4 either way
```

The second row is the recurrence's answers, one per position. The third row is not a row of anything. Its
entries came from four different places in the list — the 1 at index 1, the 2 at index 6, the 5 at index 4, the
6 at index 7 — so it is not even a subsequence, since 2 comes after 5 in the list. Only its *length* means
anything.

That is why this algorithm is hard to derive from the recurrence and easy to verify against it.

## What it costs

<<< @/code/projects/contests/steps/32-subsequences/src/main.zig#both

```text
the same answer, two ways
      n     O(n^2)      O(n log n)     ratio   answer
   1000       0.51 ms      0.032 ms        16x       58
   4000      10.04 ms      0.132 ms        76x      125
  16000     206.47 ms      0.473 ms       437x      239
  64000    3722.03 ms      2.113 ms      1762x      488
```

Four times the input is sixteen times the quadratic work and about four times the other, so the ratio roughly
quadruples down the column: 16, 76, 437, 1762. At 64,000 the quadratic version takes almost four seconds, which
in a contest is the whole budget.

## Getting the subsequence back

The length is often not what is asked for. And `tails` cannot be read back as an answer, so recovering the picks
needs more:

<<< @/code/projects/contests/steps/32-subsequences/src/lis.zig#recover

```text
200000 numbers: longest increasing run is 874, found in 7.9 ms
  the picks are in order: yes, and increasing: yes
  Both checked rather than assumed: a length that matches proves neither.
```

Both properties are checked rather than trusted. A set of indices of the right *size* that is not in order, or
whose values are not increasing, would pass a length comparison and be wrong — so the test asserts what the
answer is supposed to mean, not what it is supposed to measure.

## In the project

Two exhaustive tests, 2,000 cases each. The first compares the fast version with the recurrence on lists drawn
from a deliberately **small** range, so ties are common: ties are where strict and non-strict increase part
company, and where `lowerBound` versus `upperBound` decides the answer.

The second checks the recovered indices are in order and increasing, not merely that there are the right number
of them.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/32-subsequences/src/lis.zig [lis.zig]
<<< @/code/projects/contests/steps/32-subsequences/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/dynamic-programming/02-subsequences) Quizzes on what you just read, a
snippet to predict, a bug to fix, and this step to build yourself.
:::
