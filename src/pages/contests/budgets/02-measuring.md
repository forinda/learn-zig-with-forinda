---
title: "Measuring"
description: "Why one timing is not a measurement, taking the best of several runs instead of the average, and reading a growth rate off real numbers to check the one you predicted."
group: "Problems and budgets"
order: 2
step: 02-measuring
level: "warm-up"
---

# Measuring

The last step predicted a growth rate from the constraints. This one checks it against the clock, because a
prediction you never test is a belief.

The check is simple. Double the input and see what happens to the time. A linear pass should take about twice as
long; a quadratic one, about four times. Those two are far enough apart to tell by eye.

## One run is not a measurement

Here is the first attempt at the linear table, timing each size once:

```text
       n        time    vs before   reads as
  131072     0.067 ms           -   -
  262144     0.102 ms        1.52   linear-ish (n or n log n)
  524288     0.568 ms        5.60   quadratic
 1048576     0.896 ms        1.58   linear-ish (n or n log n)
 2097152     1.753 ms        1.96   linear-ish (n or n log n)
```

The third row says a loop that adds up a slice is quadratic. It is not — it is the same loop as the rows either
side of it. Something else wanted the processor for a moment, and the measurement recorded that instead.

## Take the best, not the average

Everything that disturbs a timing makes it **longer**. Another process taking the core, a cache the program has not
warmed, the clock's own granularity — all of them add. Nothing makes a run finish faster than the work actually
took.

So the fastest of several runs is the one with the least noise in it. That is why the minimum, not the mean, is the
right statistic for a timing. An average keeps the noise and hides how much of it there was; a minimum throws it
away.

<<< @/code/projects/contests/steps/02-measuring/src/main.zig#linear

Nine runs each, keeping the best:

```text
adding up a slice (best of 9)
       n        time    vs before   reads as
  131072     0.036 ms           -   -
  262144     0.081 ms        2.25   linear-ish (n or n log n)
  524288     0.202 ms        2.49   linear-ish (n or n log n)
 1048576     0.501 ms        2.49   linear-ish (n or n log n)
 2097152     1.500 ms        2.99   linear-ish (n or n log n)
```

Every row now agrees with every other row, which is the first thing a measurement has to do before it is worth
reading.

## What the ratios still show

Look closely and the ratios are not 2.0 — they climb from 2.25 to 2.99. A linear pass should double.

That is real, and it is not noise: the slice has outgrown the processor's cache. At the largest size it is 16
megabytes of `i64`, which no cache on this machine holds, so every pass is limited by how fast memory can be
fetched rather than by how fast the additions happen. The work is still linear in `n`; the cost per item went up.

This is worth noticing now because it is the whole subject of [the hidden
constant](/contests/budgets/05-the-hidden-constant), where it decides which of two algorithms wins.

## Honest verdicts

The verdict only distinguishes what a timing can actually distinguish. Doubling `n` multiplies an $O(n)$ pass by 2
and an $O(n \log n)$ pass by a little over 2 — about 2.1 at these sizes. No measurement tells those apart, so the
code does not pretend to:

<<< @/code/projects/contests/steps/02-measuring/src/measure.zig#verdict

The boundaries sit between the rates rather than on them, so a linear pass measuring 2.3 instead of 2.0 still reads
as linear. A test pins both the predicted values and the noisy ones either side.

## In the project

The quadratic table uses much smaller sizes, and it is still the slower of the two:

<<< @/code/projects/contests/steps/02-measuring/src/main.zig#quadratic

```text
$ zig build run -Doptimize=ReleaseFast
counting pairs that sum to zero (best of 5)
       n        time    vs before   reads as
    1024     0.221 ms           -   -
    2048     0.758 ms        3.44   quadratic
    4096     3.355 ms        4.43   quadratic
    8192    13.388 ms        3.99   quadratic
```

Each doubling costs about four times as much, which is what $O(n^2)$ means. Note the sizes: the quadratic table
stops at 8,192 and already takes longer than the linear one does at 2,097,152 — **256 times the input, a tenth of
the time**.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/02-measuring/src/measure.zig [measure.zig]
<<< @/code/projects/contests/steps/02-measuring/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/budgets/02-measuring) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
