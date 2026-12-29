---
title: "When nothing changes"
description: "Check your understanding of why the prefix table is one entry longer than its input, what an update costs, and how to read the update-to-query ratio off the constraints."
group: "Range queries"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 13-when-nothing-changes
competency: "I can answer range sums with updates in logarithmic time"
---

# When nothing changes

**Read first:** [When nothing changes](/contests/range-queries/01-when-nothing-changes) in Contests. This lesson
checks you understood it.

## Recall

::: quiz Why is the prefix table one entry longer than the array it covers?
- [ ] To hold the total separately
- [x] So `prefix[0]` is 0 and a range starting at the beginning needs no special case
- [ ] To leave room for an update
- [ ] Because the last entry is unused

`rangeSum(p, 0, k)` is then `p[k] - p[0]`, which is the same expression as every other range.
:::

::: quiz What does one point update cost a prefix table?
- [ ] $O(1)$: change the value and the table entry
- [ ] $O(\log n)$
- [x] $O(n)$: every running total after the changed value is now wrong
- [ ] Nothing, if the query ranges avoid the changed index

That is the whole weakness, and the reason the rest of the stage exists.
:::

::: quiz The run reported that the table "stops paying at about 16,550 updates against 100,000 queries", comparing rebuilding with adding each range up from scratch. What ratio is that?
- [ ] About one update per thousand queries
- [x] About one update per six queries
- [ ] About one update per hundred queries
- [ ] Equal numbers of each

That ratio is measured against adding each range up from scratch, which is the only other thing this step has
built. It is not the ratio at which a prefix table stops being the right structure — the next step puts that at
about one update in a thousand.
:::

::: quiz A problem states $n \le 200000$, $q \le 200000$ queries, and no updates. What should you reach for?
- [x] A prefix table — two reads per query, and nothing in the stage is faster
- [ ] A Fenwick tree, in case updates are added later
- [ ] A segment tree, as the general answer
- [ ] A sparse table, for the $O(1)$ query

Reaching for a tree here costs time to write, time to run, and nothing is gained.
:::

## Predict

::: quiz The values are `{-5, 10, -3}`. What does the prefix table hold?

- [x] `{0, -5, 5, 2}`
- [ ] `{0, 5, 10, 2}`
- [ ] `{-5, 5, 2}`
- [ ] `{0, 5, 15, 18}`

The running total dips below zero at the first entry and climbs back. A `usize` here would wrap on the first value,
which is why the table holds `i64`.
:::

## Fix it

::: quiz This `rangeSum` is correct for ranges that start at 0 and wrong everywhere else. What is it missing?

```zig
pub fn rangeSum(prefix: []const i64, lo: usize, hi: usize) i64 {
    _ = lo;
    return prefix[hi];
}
```

- [ ] It should return `prefix[hi] - prefix[hi - 1]`
- [x] It never subtracts the part before `lo`, so it returns the total of everything up to `hi`
- [ ] It should assert `hi < prefix.len`
- [ ] It needs the array as well as the table

It passes any test whose ranges all begin at the start — which is what a hand-written example tends to look like.
The exhaustive test over every `lo` and `hi` catches it immediately.
:::

## Build it

```text
$ cd code/projects/contests/steps/13-when-nothing-changes
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests check a worked example, every range of several random arrays against adding the range up directly, the
empty array, and that the table goes negative when the values do.

### Exercise

Add a two-dimensional version: `build2d` over a grid, and a `rectangleSum` that answers in four reads using
inclusion-exclusion. Write the exhaustive test first — every rectangle of a small random grid — because the sign
pattern on those four reads is easy to get wrong and hard to spot.

Then work out, and then measure, what a single cell update costs the 2D table. The answer is worse than $O(n)$.
