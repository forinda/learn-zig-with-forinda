---
title: "Segment trees"
description: "Check your understanding of why an operation without an inverse needs blocks rather than prefixes, the odd-index rule in the query walk, and the rotation caveat."
group: "Range queries"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 15-segment-trees
competency: "I can build a segment tree and extend it to range updates"
---

# Segment trees

**Read first:** [Segment trees](/contests/range-queries/03-segment-trees) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why can a Fenwick tree not answer a range minimum?
- [ ] Its slots are too small to hold a minimum
- [x] It recovers a range by subtracting one prefix from another, and a minimum has no inverse to subtract with
- [ ] Minimums need more than $\log n$ steps
- [ ] It could, with a second array

The smallest of the first 90 and the smallest of the first 10 say nothing about items 10 to 90.
:::

::: quiz In the query walk, why is a node taken immediately when its index is odd?
- [ ] Odd nodes are leaves
- [x] An odd index means the node is not fully inside the range one level up, so it cannot be inherited from a parent
- [ ] To keep the two ends in step
- [ ] Because the root is at index 1

Even-indexed nodes pair up into a parent that the next level will handle.
:::

::: quiz Why does `query` keep two running answers, `left` and `right`, instead of one?
- [ ] To halve the number of calls to `combine`
- [ ] Because the two ends finish at different levels
- [x] Because the walk meets the blocks out of order, so one accumulator would combine them in the order it met
  them rather than the order they lie in
- [ ] Because `identity` cannot be shared between the two ends

With one accumulator, four leaves `a b c d` give `cab` for `[0, 3)`. Sum, min, max and gcd never notice; matrix
products and concatenation do.
:::

::: quiz For sums, the segment tree cost two to four times the time and exactly 2× the memory of the Fenwick tree.
What follows?
- [ ] Use the segment tree anyway; the difference is small
- [x] Use a Fenwick tree when sums are all you need, and a segment tree when the operation has no inverse
- [ ] Use a prefix table instead of either
- [ ] The segment tree implementation needs optimising

Generality you are not using is cost you are paying. The memory figure is the solid one: the time ratio moves run
to run, because at these sizes the Fenwick side is quick enough to be noisy.
:::

## Predict

::: quiz A `MinTree` is built over `{3, 1, 4}` — three leaves, not a power of two. What does `query(1, 1)` return?

- [x] `maxInt(i64)`, the identity, because the range is empty
- [ ] `1`
- [ ] `3`
- [ ] It panics on the assertion

An empty range combines nothing, so the answer is whatever leaves the combination unchanged. For a sum that is 0;
for a minimum it must be the largest representable value, or an empty range would wrongly report 0 as the smallest.
:::

## Fix it

::: quiz This query walk is missing one line and returns a wrong answer whenever the left end lands on an odd node.
What is missing, and what goes wrong?

```zig
while (l < h) {
    if (l % 2 == 1) answer = combine(answer, self.nodes[l]);
    if (h % 2 == 1) { h -= 1; answer = combine(answer, self.nodes[h]); }
    l /= 2;
    h /= 2;
}
```

- [ ] `h` should increment rather than decrement
- [x] `l += 1` after taking the node — without it the left end never advances past that block, so the walk climbs
  into its parent and pulls in values from **outside** the range
- [ ] The loop should run while `l <= h`
- [ ] `answer` should start from `nodes[l]`

It is worth being precise about the damage, because "it counts a node twice" is the tempting answer and it is not
what happens. Over `{1, 9, 7, 8}`, `query(1, 3)` should be `min(9, 7) = 7`; the walk above returns **1**, a value
at index 0 that was never asked for. No idempotent operation survives that, so the step's `MinTree` checks catch
it just as the `SumTree` ones do.
:::

## Build it

```text
$ cd code/projects/contests/steps/15-segment-trees
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The exhaustive test runs sizes 1, 2, 3, 5, 8, 13, 16 and 17 — the non-powers of two are where the rotated layout
would bite — and checks both operations over every range after each of 60 random updates.

### Exercise

Add a `GcdTree` using `std.math.gcd`. It associates and ignores argument order, so it fits the same layout; add it
to the exhaustive test and confirm.

Then make the order bug happen on purpose. Take the concatenating tree the step already tests, collapse `left` and
`right` back into a single `answer`, and find the smallest range that comes out wrong. Check the full range first
and watch it pass — that is the case which hides the bug, and the reason a test that only asks for `[0, n)` proves
nothing.
