---
title: "Intervals"
description: "The family where the state is a range and the loop goes over lengths, plus a measurement of exactly how wrong the obvious greedy idea is: 17.5% of the time, by about 3%."
group: "Dynamic programming"
order: 4
step: 34-intervals
level: "standard"
---

# Intervals

A row of piles. Merging two neighbouring piles costs the sum of the two. Merge everything into one pile, as
cheaply as possible.

The state is a **range**, and the recurrence tries every place to make the final merge. That last choice is the
shape of the whole family: the answer for a range is the best over every way of splitting it.

## The recurrence

<<< @/code/projects/contests/steps/34-intervals/src/interval.zig#recurrence

The `sum(lo..hi)` term sits **outside** the minimum, because the final merge joins two piles that between them
hold everything in the range however the range was split. Only the order of the earlier merges is in doubt.

## The loop order follows from it

<<< @/code/projects/contests/steps/34-intervals/src/interval.zig#loop

A range of length $L$ is answered in terms of strictly shorter ranges, so filling by increasing length means
everything needed is already there. Looping over `lo` and `hi` directly, in either order, reads cells that have
not been written — and reads whatever was in that memory, which is usually a plausible-looking wrong answer
rather than a crash.

The loop order is not a trick to memorise. It is read off the recurrence: *what does a cell depend on, and what
order makes those come first.*

`prefix` turns `sum(lo..hi)` into a subtraction, which is [stage 3's prefix table](/contests/range-queries/01-when-nothing-changes)
doing a job inside stage 6's algorithm.

## How wrong the obvious idea is

Merging the cheapest neighbouring pair each time looks right. Rather than assert it is not, measure it:

<<< @/code/projects/contests/steps/34-intervals/src/main.zig#greedy

```text
$ zig build run -Doptimize=ReleaseFast
merging the cheapest neighbouring pair, over 20000 random rows of 2 to 8 piles
  it is worse on 3510 of them (17.5%)
  average overspend when wrong 3.0%, worst 10.6%
  the worst row: 47 47 44 20 27
```

Be careful what those numbers say. Greedy is right about **five times in six**, and when it is wrong it
overspends by about 3%. As an approximation it is decent.

As an answer it is useless — because a few percent off is a wrong answer, and 17.5% is how often you would be
told so. No tie-breaking rule rescues it either: the split has to be tried, which is what the recurrence does
and greedy does not.

This is worth more than "greedy is wrong here". A wrong idea that is wrong by miles is easy to discard. A wrong
idea that is right five times in six is the one that passes your own tests and fails the judge's.

## The cube, measured

<<< @/code/projects/contests/steps/34-intervals/src/main.zig#cubic

```text
filling an n-by-n interval table
      n        steps         time      memory
    100       166666       0.20 ms      78 KB
    200      1333333       1.40 ms     312 KB
    400     10666666       9.56 ms    1250 KB
    800     85333333      66.54 ms    5000 KB
```

0.20, 1.40, 9.56, 66.54 — each about seven times the last, which is what doubling $n$ does to a cube.

At $n = 5000$ that is $2 \times 10^{10}$ steps and 200 MB, both past a contest limit. The way to know is to work
it out before writing the loop. An interval problem with $n$ in the thousands is telling you it is not this
recurrence.

## In the project

The main cross-check is against the recurrence, on 400 random rows. But there is a second test that catches a
different kind of mistake: the answer must never be *worse* than greedy, and must be strictly better on at least
some cases.

The second half of that matters. If the table ever came out equal to greedy everywhere, either greedy is optimal
— and the whole step is pointless — or the table is silently computing the greedy answer. The test asserts
`strictly_better > 0` for exactly that reason.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/34-intervals/src/interval.zig [interval.zig]
<<< @/code/projects/contests/steps/34-intervals/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/dynamic-programming/04-intervals) Quizzes on what you just read, a
snippet to predict, a bug to fix, and this step to build yourself.
:::
