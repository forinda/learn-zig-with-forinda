---
title: "A recurrence, then a loop"
description: "The method, on the knapsack: write the recurrence first and the loop second, and measure what the loop actually saves — 18 ms against 0.005 ms at 28 items."
group: "Dynamic programming"
order: 1
step: 31-recurrences
level: "warm-up"
---

# A recurrence, then a loop

Dynamic programming is usually taught as a list of problems. This stage teaches it as six **families**, and
every one of them is written the same way round:

**A recurrence first. A loop second.**

The recurrence says what the answer to a subproblem is in terms of smaller ones. The loop is bookkeeping: fill
the table in an order where everything a cell needs is already there. Writing the loop first is how people get
stuck, because the loop is the part that does not explain itself.

## The warm-up

A bag that holds `room` units of weight, items with a weight and a value, and the question of the most value that
fits.

<<< @/code/projects/contests/steps/31-recurrences/src/knapsack.zig#recurrence

That is correct and exponential: it asks the same question over and over. What makes it a dynamic programming
problem is that there are only $n \cdot (room + 1)$ **distinct** questions, so the repeats are the entire cost.

## The loop

<<< @/code/projects/contests/steps/31-recurrences/src/knapsack.zig#loop

One row, not a table. `best[r]` is the most value that fits in `r` room using the items so far, and each item is
folded in by reading the row as it was *before* that item.

**That is what the downwards sweep achieves.** Upwards, `best[r - w]` would already include this item, and the
item would be usable more than once — which is a different problem, and a correct answer to it. The recurrence
never mentions the direction; this is a loop detail, and it is the only one that matters here.

## What the loop saves

<<< @/code/projects/contests/steps/31-recurrences/src/main.zig#repeats

```text
$ zig build run -Doptimize=ReleaseFast
the same recurrence, run two ways
  items   room      recursion         loop     distinct questions
     10     60        0.004 ms    0.0028 ms         610
     16     60        0.051 ms    0.0029 ms         976
     20     60        0.171 ms    0.0038 ms        1220
     24     60        1.619 ms    0.0042 ms        1464
     28     60       18.134 ms    0.0048 ms        1708
```

The recursion doubles with each item: 0.004 ms to 18 ms over eighteen items. The loop grows by one row of 61
cells, from 0.0028 ms to 0.0048 ms. Same recurrence, same answers — the only difference is not asking twice.

Look at the last column. At 28 items there are 1,708 distinct questions, and the recursion asked about 270
million.

## Saying what a table costs

<<< @/code/projects/contests/steps/31-recurrences/src/main.zig#cost

```text
what a table costs, before filling it
  items     room        cells      memory        time
      100     1000       100100         7 KB   fine
     1000     1000      1001000         7 KB   fine
     1000   100000    100001000       781 KB   fine
   100000   100000   10000100000       781 KB   too slow
```

This is the stage's third competency and the one people skip. The memory column is **one row**, not the table,
because each item only reads the row as it was before it — so memory is driven by `room` alone, and the item
count is free.

The last line is the one to notice. $n \cdot room$ is $10^{10}$ cells: no amount of tidy code fixes that, and a
problem stating those limits wants a different idea. Working this out takes ten seconds and saves an hour.

```text
100000 items, room 10000: 1000100000 cells
  filled in 485 ms, best value 2330595
  2063 million cells a second, on 78 KB of row
```

A billion cells in half a second, on 78 KB. The same recursion would need about $2^{100000}$ calls.

## In the project

The cross-check is the strongest kind available in this stage: the slow recursion **is** the specification, so
the test compares the implementation against the definition rather than against a second implementation of the
same idea. 300 random cases for the once-only version and 300 for the repeating one, each against its own
recurrence.

There is also a test pinning the sweep direction: one item of weight 3 and value 10 in a bag of 10 gives 10
downwards and 30 upwards. If that ever came out equal, the two functions would have collapsed into one.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/31-recurrences/src/knapsack.zig [knapsack.zig]
<<< @/code/projects/contests/steps/31-recurrences/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/dynamic-programming/01-recurrences) Quizzes on what you just read, a
snippet to predict, a bug to fix, and this step to build yourself.
:::
