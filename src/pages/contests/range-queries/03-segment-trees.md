---
title: "Segment trees"
description: "Range queries for any operation that associates, not only ones that can be subtracted, and what the extra generality costs against a Fenwick tree measured on the same sums."
group: "Range queries"
order: 3
step: 15-segment-trees
level: "standard"
---

# Segment trees

A Fenwick tree answers sums. Ask it for the smallest value in a range and there is no way to get there, and the
reason is worth stating precisely because it decides when you need this page.

## Why a minimum is different

A Fenwick tree recovers a range from two prefixes: the total of `[lo, hi)` is the total of the first `hi` minus the
total of the first `lo`. That works because addition has an **inverse** — subtraction undoes it.

A minimum has none. Knowing the smallest value in the first 90 items and the smallest in the first 10 tells you
nothing about items 10 to 90. The step says so as a test:

```zig
test "a minimum cannot be recovered by subtracting prefixes, which is why this exists" {
    const xs = [_]i64{ 1, 9, 7, 8 };
    try testing.expectEqual(@as(i64, 1), min.query(0, 4));
    try testing.expectEqual(@as(i64, 1), min.query(0, 2));
    try testing.expectEqual(@as(i64, 7), min.query(2, 4)); // not derivable from the two above
}
```

So instead of prefixes, keep the answer for each **block**, and assemble a range out of blocks rather than
recovering it by cancellation. That needs no inverse — only that the operation associates.

## The layout

Leaf `i` lives at `nodes[count + i]`, and every internal node is the combination of its two children. The whole
thing is one flat array of `2n`.

Updating is a walk from a leaf to the root, mending each node on the way:

<<< @/code/projects/contests/steps/15-segment-trees/src/segment.zig#update

Querying walks inwards from both ends at the bottom:

<<< @/code/projects/contests/steps/15-segment-trees/src/segment.zig#query

The odd-index test is the part worth sitting with. If the left end sits on an odd node, that node is the start of a
block that is **not** fully inside the range one level up, so it has to be taken now rather than inherited from a
parent. Same for the right end. Then both ends halve and the next level repeats.

## The caveat nobody mentions

This flat bottom-up layout, with a count that is not a power of two, puts the leaves in a **rotated** order. The
query still returns the right set of leaves, but not in left-to-right order — so `combine` must not care about the
order of its arguments.

Minimum, maximum, sum and greatest common divisor are all fine. Matrix multiplication and string concatenation are
not. Those need a power-of-two count, or a recursive layout.

The step's exhaustive test runs at sizes 1, 2, 3, 5, 8, 13, 16 and 17 for exactly this reason — the non-powers are
where a layout bug hides, and testing only at 8 and 16 would find nothing.

## What the generality costs

Both structures answer sums. Running them against each other on the same million values:

```text
$ zig build run -Doptimize=ReleaseFast
200000 range sums
  Fenwick tree       13.84 ms   8388616 bytes
  segment tree       30.77 ms   16777216 bytes
  segment tree is 2.22x the time and 2x the memory, for sums

200000 range minimums took 30.01 ms
smallest value found anywhere: -1000
```

**2.22× the time and 2× the memory** to answer the question a Fenwick tree already answers. If sums are all you
need, the Fenwick tree is the right structure and this one is overkill.

What the extra buys is the third line: 200,000 range minimums, which the Fenwick tree cannot do at all.

## Choosing between them

- **Sums only, with point updates** → Fenwick tree. Shorter to write, half the memory, twice the speed.
- **Anything without an inverse** — min, max, gcd → segment tree.
- **Range updates as well as range queries** → the next page.

## In the project

The tree is generic over its operation, so `SumTree` and `MinTree` are two instantiations of the same twenty lines
and both are checked by the same exhaustive test. A bug in the query walk would have to be a bug for both
operations at every size to go unnoticed.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/15-segment-trees/src/segment.zig [segment.zig]
<<< @/code/projects/contests/steps/15-segment-trees/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/range-queries/03-segment-trees) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
