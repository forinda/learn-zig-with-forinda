---
title: "Fenwick trees"
description: "Check your understanding of the lowest-set-bit trick, why the tree is 1-based, and why one update in a thousand is enough to beat a prefix table."
group: "Range queries"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 14-fenwick-trees
competency: "I can answer range sums with updates in logarithmic time"
---

# Fenwick trees

**Read first:** [Fenwick trees](/contests/range-queries/02-fenwick-trees) in Contests. This lesson checks you
understood it.

## Recall

::: quiz What does slot 12 of a Fenwick tree hold?
- [ ] The twelfth value
- [ ] The total of the first twelve values
- [x] The total of four values ending at index 12, because 4 is the lowest set bit of `1100`
- [ ] The total of twelve values

Each slot's block length is its own lowest set bit, which is what makes both loops work.
:::

::: quiz Why is the tree 1-based?
- [ ] To match the prefix table's extra entry
- [x] Because `lowBit(0)` is 0, so a walk from index 0 would add nothing and never terminate
- [ ] To leave room for the total
- [ ] Because Zig slices are 0-based and the tree must differ

A hang rather than a wrong answer, which is at least easy to notice.
:::

::: quiz With **no** updates, the prefix table beat the Fenwick tree 0.20 ms to 0.79 ms. Why keep the Fenwick tree?
- [ ] It uses less memory
- [x] Because its cost barely moves as updates are added, while the prefix table's explodes — 0.93 ms against 17,318
  ms at 9,000 updates
- [ ] It is more accurate on large totals
- [ ] It answers minimums as well as sums

The decision is about the mix of operations, not about either one alone.
:::

::: quiz Why does `add` walk *up* by adding the low bit, while `prefixSum` walks *down* by subtracting it?
- [ ] They are inverses of each other and either direction would do
- [x] `add` must reach every block that contains the index; `prefixSum` must visit the blocks that tile the prefix
  exactly once each
- [ ] Because the tree is 1-based
- [ ] To avoid visiting the root twice

Two different questions about the same blocking, which is why one line of bit arithmetic serves both.
:::

## Predict

::: quiz A Fenwick tree over 8 values. `add(0, 5)` is called. Which slots change?

- [x] 1, 2, 4 and 8 — each the next larger block containing the last
- [ ] Only slot 1
- [ ] 1, 3, 5 and 7
- [ ] All eight

Index 0 becomes `i = 1`. Then `1 + lowBit(1) = 2`, `2 + lowBit(2) = 4`, `4 + lowBit(4) = 8`. Four slots for eight
values, which is $\log_2 8 + 1$.
:::

## Fix it

::: quiz This `prefixSum` returns the right answer for some counts and silently wrong ones for others. Which, and
why?

```zig
var total: i64 = 0;
var i = count;
while (i > 0) : (i -= 1) total +%= self.tree[i];
```

- [ ] It is correct but $O(n)$ instead of $O(\log n)$
- [x] It adds every slot rather than the tiling ones, so blocks overlap and values are counted many times — right
  only when every block has length 1
- [ ] It misses the slot at `count`
- [ ] It loops forever when `count` is 0

Stepping down by 1 instead of by `lowBit(i)` visits slots whose blocks nest inside each other. For a 1-element array
the two agree, which is exactly the size a quick test uses.
:::

## Build it

```text
$ cd code/projects/contests/steps/14-fenwick-trees
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover the low-bit values on the indices the walks actually visit, a worked example, that one-pass `fill`
matches adding one at a time, every range after each of 200 random updates, the single-element and empty trees, and
that a walk never visits more slots than the index has bits.

### Exercise

Add a `set(index, value)` that replaces rather than adds, by reading the current value first. Getting the current
single value out of a Fenwick tree is `rangeSum(index, index + 1)`, which costs two walks — work out whether there
is a cheaper way, and write the test before you optimise it.

Then find the ratio yourself. Change the operation mix until the two structures take the same time on your machine,
and compare that ratio to the one in the page.
