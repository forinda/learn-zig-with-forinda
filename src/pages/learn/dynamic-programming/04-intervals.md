---
title: "Intervals"
description: "Check your understanding of why the loop goes over lengths, why the sum sits outside the minimum, and what it means that greedy is right five times in six."
group: "Dynamic programming"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 34-intervals
competency: "I can recognise which dynamic programming family a problem belongs to"
---

# Intervals

**Read first:** [Intervals](/contests/dynamic-programming/04-intervals) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why does the loop go over range **lengths** rather than over `lo` and `hi` directly?
- [ ] It is faster
- [x] A range is answered in terms of strictly shorter ranges, so increasing length is the order that has
  everything ready
- [ ] It uses less memory
- [ ] To keep the table symmetric

And read off the recurrence, not memorised: what does a cell depend on, and what order puts those first.
:::

::: quiz Why does the `sum(lo..hi)` term sit outside the minimum?
- [ ] Because it is constant across the whole problem
- [x] Because the final merge joins two piles that between them hold the whole range, however it was split —
  only the earlier merges are in doubt
- [ ] Because the prefix table computes it separately
- [ ] Because adding it inside would double-count

Which is also why the prefix table can supply it in one subtraction.
:::

::: quiz What happens if you loop over `lo` and `hi` directly in the wrong order?
- [ ] An index out of bounds
- [x] It reads cells that have not been written, giving a plausible-looking wrong answer rather than a crash
- [ ] An infinite loop
- [ ] The same answer, more slowly

The worst kind of bug in this family: nothing fails, the number is just wrong.
:::

::: quiz Greedy was wrong on 17.5% of rows, overspending by about 3%. Why is that worse news than being wrong by
miles?
- [ ] Because 3% compounds
- [x] Because an idea that is right five times in six passes your own tests and fails the judge's — a wildly
  wrong idea is easy to discard
- [ ] Because the error grows with $n$
- [ ] Because it means the table is also approximate

A few percent off is still a wrong answer. The 17.5% is how often you would be told so.
:::

## Predict

::: quiz The piles are `1 2 3`. What is the cheapest total, and what does merging the cheapest neighbouring pair
first give?

- [x] 9 either way here — `(1,2)` costs 3, then `3 + 3` costs 6, totalling 9; greedy picks the same pair
- [ ] 9 optimal, 11 greedy
- [ ] 11 optimal, 9 greedy
- [ ] 6 either way

Greedy happens to be right on this one, which is the point of the 20,000-row measurement: single examples do not
settle it.
:::

## Fix it

::: quiz This fills the interval table and gives wrong answers on ranges longer than 2. What is wrong?

```zig
for (0..n) |lo| {
    for (lo + 1..n) |hi| {
        var best: u64 = std.math.maxInt(u64);
        for (lo..hi) |mid| {
            best = @min(best, table[lo * n + mid] + table[(mid + 1) * n + hi]);
        }
        table[lo * n + hi] = best + (prefix[hi + 1] - prefix[lo]);
    }
}
```

- [ ] `best` should start at zero
- [x] The loop order — `table[(mid + 1) * n + hi]` is a range starting after `lo`, which this order has not
  filled yet
- [ ] The prefix indices are off by one
- [ ] `@min` should be `@max`

Ranges of length 2 are right, because their only split uses two single piles, which were initialised. Everything
longer reads uninitialised memory.
:::

## Build it

```text
$ cd code/projects/contests/steps/34-intervals
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests check the loop against its recurrence on 400 random rows, and separately that the answer is never
worse than greedy and is strictly better on some — the second half guards against the table silently computing
the greedy answer.

### Exercise

Report the merge order, not only its cost. Record which `mid` won for each range, then walk it back into a list
of merges and check the costs add up to the reported total.

Then find the smallest row where greedy is wrong. Search exhaustively over short rows of small values, and
compare what you find with the page's worst case of `47 47 44 20 27`. Being able to produce the smallest
counterexample to an idea is worth more than knowing the idea is wrong.
