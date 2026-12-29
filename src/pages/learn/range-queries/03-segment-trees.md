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

::: quiz What must be true of `combine` for the flat bottom-up layout to be correct at any size?
- [ ] It must have an identity
- [ ] It must have an inverse
- [x] It must not care about the order of its arguments, because a non-power-of-two count rotates the leaves
- [ ] It must be idempotent

Sum, min, max and gcd qualify. Matrix multiplication and string concatenation do not.
:::

::: quiz For sums, the segment tree cost 2.22× the time and 2× the memory of the Fenwick tree. What follows?
- [ ] Use the segment tree anyway; the difference is small
- [x] Use a Fenwick tree when sums are all you need, and a segment tree when the operation has no inverse
- [ ] Use a prefix table instead of either
- [ ] The segment tree implementation needs optimising

Generality you are not using is cost you are paying.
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
What is missing?

```zig
while (l < h) {
    if (l % 2 == 1) answer = combine(answer, self.nodes[l]);
    if (h % 2 == 1) { h -= 1; answer = combine(answer, self.nodes[h]); }
    l /= 2;
    h /= 2;
}
```

- [ ] `h` should increment rather than decrement
- [x] `l += 1` after taking the node — without it, `l / 2` re-enters the same subtree and the node is combined twice
- [ ] The loop should run while `l <= h`
- [ ] `answer` should start from `nodes[l]`

For a minimum, counting a node twice is harmless, so a `MinTree` test passes and a `SumTree` test fails. Testing
only the idempotent operation would hide it — which is why the step's exhaustive test runs both.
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

Then try to add a tree whose operation **does** care about order — concatenating two short strings is the easiest —
and find the smallest non-power-of-two size at which it gives a wrong answer. That failure is the caveat on the page,
made concrete.
