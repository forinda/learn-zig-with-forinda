---
title: "Grids"
description: "The family where the recurrence writes itself and the memory is easiest to waste: one row instead of the table, and the 762 MB that kills you before the 76 GB does."
group: "Dynamic programming"
order: 3
step: 33-grids
level: "standard"
---

# Grids

A grid, a move set — usually right and down — and a question about the routes from one corner to the other. The
recurrence writes itself, because a cell can only be entered from the cells its moves come from.

What this family is really for is the habit of asking what the table costs **before** filling it.

## Counting routes

<<< @/code/projects/contests/steps/33-grids/src/grid.zig#count

One row. `row[c]` holds the cell above right until the moment it is overwritten, at which point it holds this
row — so `row[c] + row[c - 1]` is exactly "from above, plus from the left". No second array and no copying, and
**the order of the two reads is what makes it work**.

## One operator's difference

<<< @/code/projects/contests/steps/33-grids/src/grid.zig#cheapest

The cheapest route is the same recurrence with `min` where the counting had `+`. Recognising that two problems
share a recurrence and differ only in the operator is most of what "which family is this?" means — and it is why
this stage is organised by family rather than by problem.

## What the table costs

<<< @/code/projects/contests/steps/33-grids/src/main.zig#memory

```text
$ zig build run -Doptimize=ReleaseFast
what a grid table costs, one row against all of it
     rows     cols          cells    whole table    one row
     1000     1000        1000000          7 MB      7 KB
    10000    10000      100000000        762 MB     78 KB
   100000   100000    10000000000      76293 MB    781 KB
```

The time is the same either way — every cell is still visited once. What one row saves is the **memory limit**,
which is the one that fails first.

And it fails at the second line, not the third. 762 MB is already past most contest limits, and that is only a
10,000-square grid — a size that sounds entirely reasonable. The third line is 76 GB, which is obviously
impossible; the second is the one that catches people, because nothing about `10000 x 10000` looks alarming.

```text
20000x20000 with a fifth of the cells blocked: 400000000 cells
  filled in 635 ms, using 156 KB of row
  routes mod 2^64: 862368125353459712
  the whole table would have been 2 GB
```

400 million cells in 635 ms on 156 KB. Note the word **mod**: the count overflowed `u64` long ago, which is why
these problems are nearly always stated modulo something, which [stage 7](/contests/numbers/03-modular) is about.

## The cheapest route

<<< @/code/projects/contests/steps/33-grids/src/main.zig#operator

```text
4000x4000, costs 1 to 9: cheapest route 22322 over 7999 cells
  filled in 38 ms, average cost per cell 2.79
```

Costs run 1 to 9, averaging 5, and the route averages **2.79** — well under. With two choices at every cell there
is a great deal of room to avoid the 9s, and the gap between 5 and 2.79 is a reasonable intuition to carry: a
long path with a choice at every step does much better than the average of its options.

## In the project

Both loops are checked against their own recurrences, written out as direct recursions, on 500 random grids
each. The recursion is the specification; the one-row loop is the thing that could be wrong.

The targeted tests are about the awkward cells rather than the common ones: a blocked centre, a blocked start,
a blocked finish, a single cell, and a single row. The blocked start is the interesting one — it has to give
zero, and an implementation that sets `row[0] = 1` before checking `blocked` gives one.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/33-grids/src/grid.zig [grid.zig]
<<< @/code/projects/contests/steps/33-grids/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/dynamic-programming/03-grids) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
