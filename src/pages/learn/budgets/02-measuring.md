---
title: "Measuring"
description: "Check your understanding of why one timing is not a measurement, why the minimum beats the average, and what a doubling ratio tells you."
group: "Problems and budgets"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 02-measuring
competency: "I can measure what my program costs instead of guessing"
---

# Measuring

**Read first:** [Measuring](/contests/budgets/02-measuring) in Contests. This lesson checks you understood it.

## Recall

::: quiz Why is the minimum of several runs a better timing than their average?
- [ ] The minimum is easier to compute
- [x] Everything that disturbs a run makes it longer, so the fastest run has the least noise in it
- [ ] The average is biased towards the first run
- [ ] They are equivalent; the minimum is just conventional

Nothing makes a run finish faster than the work took. Noise is one-sided, so averaging keeps it and hides how much
there was.
:::

::: quiz You double `n` and the time multiplies by about 4. What does that say?
- [ ] The measurement is noisy
- [x] The work grows roughly as $n^2$
- [ ] The work grows roughly as $n \log n$
- [ ] The slice no longer fits in cache

Doubling the input quadruples a quadratic cost: $(2n)^2 = 4n^2$.
:::

::: quiz Why does the verdict lump $O(n)$ and $O(n \log n)$ into one answer?
- [ ] They are the same growth rate
- [ ] $O(n \log n)$ is rare in practice
- [x] Doubling `n` multiplies one by 2 and the other by about 2.1, which no timing can tell apart
- [ ] The log is too small to measure at any size

Reporting them separately would claim a precision the measurement does not have.
:::

::: quiz The linear table's ratios climbed from 2.25 to 2.99 instead of staying at 2.0. Why?
- [ ] The loop is not actually linear
- [ ] The best-of-9 was not enough runs
- [x] The largest slice outgrew the cache, so each item costs more to fetch
- [ ] Integer addition slows down on large values

The work is still linear in `n`; the cost per item rose once the data stopped fitting in cache.
:::

## Predict

::: quiz This times a function the same way, but takes the average instead of the best. On a machine where one run
in ten is disturbed and takes 10× as long, what happens to the reported time?

```zig
var total_ns: u64 = 0;
for (0..runs) |_| total_ns += timeOnce(f, xs);
return total_ns / runs;
```

- [ ] It is unaffected: one bad run in ten averages out
- [x] It comes out roughly twice the true time, because the bad run contributes as much as the nine good ones
- [ ] It comes out ten times the true time
- [ ] It reports the bad run's time

Nine runs at 1 and one at 10 average to 1.9. The minimum would report 1.
:::

## Fix it

::: quiz This timing loop reports almost zero at every size, and the times do not grow with `n`. What is wrong?

```zig
const started = std.Io.Clock.now(.awake, io);
_ = measure.total(xs);
return elapsedSince(started, io);
```

- [ ] `.awake` is the wrong clock
- [ ] The clock's resolution is too coarse
- [x] Nothing uses the result, so the optimiser deletes the call and the loop inside it
- [ ] `elapsedSince` needs the end timestamp taken first

`_ =` discards the value, and a pure function whose result is discarded can be removed entirely. `doNotOptimizeAway`
is what stops that. In a debug build the numbers look plausible, which is worse — the bug only appears with
optimisations on, where it matters.
:::

## Build it

```text
$ cd code/projects/contests/steps/02-measuring
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Run it a few times. The ratios should land near 2 for the linear table and near 4 for the quadratic one every time;
if a single row disagrees, you have seen exactly what the best-of-9 is for.

### Exercise

Change the linear table to take the **average** of nine runs instead of the best, and run it several times. Note how
often a row now reads as the wrong growth rate.

Then put it back, and drop the largest size from `1 << 21` to `1 << 19` so the whole slice fits in cache. The ratios
should sit closer to 2.0. That difference is the cache, measured.
