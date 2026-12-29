---
title: "Lazy propagation"
description: "Check your understanding of recording a pending change instead of applying it, why the arithmetic fix works for sums, and where the crossover against a plain loop falls."
group: "Range queries"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 16-lazy-propagation
competency: "I can build a segment tree and extend it to range updates"
---

# Lazy propagation

**Read first:** [Lazy propagation](/contests/range-queries/04-lazy-propagation) in Contests. This lesson checks you
understood it.

## Recall

::: quiz When an update covers a node's whole range, what happens?
- [ ] The change is applied to every leaf below it
- [x] The node's total is corrected arithmetically and the change is recorded as pending; nothing below is touched
- [ ] The node is marked invalid and rebuilt on the next query
- [ ] The update is split at the midpoint anyway

That is the entire idea, and the only line that differs from an ordinary segment tree.
:::

::: quiz Why can the node's total be corrected without visiting its children?
- [ ] Because the children are already correct
- [x] Because adding $d$ to each of $k$ values raises their sum by exactly $d \times k$, and the node knows $k$
- [ ] Because sums are idempotent
- [ ] Because the pending array holds the old total

This is why the technique is stated for sums specifically. A different operation needs its own version of that line.
:::

::: quiz At width 1, the plain loop was ten times faster than the lazy tree. Why?
- [ ] The tree has to push pending changes down
- [x] A single value is one memory write, against a walk down a tree — the tree's cost is overhead the loop does not
  have
- [ ] The measurement at width 1 is dominated by noise
- [ ] The lazy tree is only correct for wide ranges

The crossover is around a width of a thousand, and it is measured rather than derived.
:::

::: quiz In the width table, 1000 updates each covering the **entire** array took 0.008 ms together, against 43 ms
for the plain loop. Why is the gap so extreme?
- [ ] The compiler removes the update
- [x] The range matches the root's range exactly, so the update stops at one node
- [ ] The pending array is already warm in cache
- [ ] The totals are not recomputed

One node touched per update, whatever the array's size — so a thousand of them still cost almost nothing. That is
the best case for laziness, and it is not rare in practice.
:::

## Predict

::: quiz `addRange(0, 8, 5)` on an eight-value tree, then `rangeSum(0, 8)`. How many nodes does the query look at?

- [x] One — the root's range is exactly the query's range, so the answer comes straight from `sums[1]`
- [ ] Eight, one per leaf
- [ ] Fifteen, the whole tree
- [ ] Four, one per level

And `pending[1]` is still 5 afterwards, because nothing needed to look below the root. The step asserts exactly that.
:::

## Fix it

::: quiz This `push` moves the pending change down but leaves the tree wrong. What is missing?

```zig
fn push(self: LazySum, node: usize, lo: usize, hi: usize) void {
    const delta = self.pending[node];
    if (delta == 0 or lo == hi) return;
    const mid = lo + (hi - lo) / 2;
    self.apply(node * 2, lo, mid, delta);
    self.apply(node * 2 + 1, mid + 1, hi, delta);
}
```

- [ ] It should apply to the node itself as well
- [x] `self.pending[node] = 0` — without it the change is pushed down again on every later visit, adding it
  repeatedly
- [ ] The midpoint should be `(lo + hi) / 2`
- [ ] It must not return early when `lo == hi`

The first query after an update is correct, and every one after that drifts further. A test that queries once would
pass; the exhaustive test, which queries after every update, fails on the second.
:::

## Build it

```text
$ cd code/projects/contests/steps/16-lazy-propagation
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The exhaustive test applies 120 random range updates at sizes 1, 2, 3, 7, 16 and 23, maintaining a plain array
alongside and checking every range after each update. A separate test pins the laziness itself, so that an
implementation pushing eagerly on every query — correct, but not lazy — is caught.

### Exercise

Add **range assignment** — set every value in a range to `v`, rather than adding to it. The pending value now needs
to distinguish "no pending change" from "assign 0", which an `i64` of zero cannot do. Work out what the pending
array has to hold, then write the exhaustive test before the implementation.

Then try **range add with range minimum** in the same tree. The arithmetic fix is different and simpler than the one
for sums — work out what it is, and why that makes assignment-plus-minimum harder than either alone.
