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

## Why there are two running answers

Look again at the query: it keeps `left` and `right` separately and joins them at the end, rather than accumulating
into one variable.

That is not tidiness. The walk does not meet the blocks in left-to-right order — the right end's blocks come up
before some of the left end's — so a single accumulator combines them in the order it met them. Over four leaves
`a b c d`, asking for `[0, 3)` then returns `cab`.

For a minimum, a maximum, a sum or a gcd, that costs nothing: those do not care what order their arguments arrive
in, and a single accumulator passes every test you would write for them. It is the operations that *do* care —
matrix products, concatenation — where the one-variable version is quietly wrong, and they are exactly the ones a
segment tree is otherwise good for.

Appending on the left and prepending on the right keeps each side in its own order; joining the two at the end
puts the sides the right way round. With that, the order holds at **every** count, power of two or not.

The step tests this directly with an operation that concatenates, at sizes 3, 5, 6, 7, 9 and 13 as well as the
powers of two, because the full range is the one case that hides an order bug: both ends finish at the root
together, so `[0, n)` comes out right even when `[0, n - 1)` does not. The exhaustive tests for the sum and the
minimum run at sizes 1, 2, 3, 5, 8, 13, 16 and 17 alongside.

## What the generality costs

Both structures answer sums. Running them against each other on the same million values:

```text
$ zig build run -Doptimize=ReleaseFast
200000 range sums
  Fenwick tree        6.92 ms   8388616 bytes
  segment tree       27.87 ms   16777216 bytes
  segment tree is 4.03x the time and 2x the memory, for sums

200000 range minimums took 27.59 ms
smallest value found anywhere: -1000
```

**Two to four times the time, and exactly 2× the memory**, to answer the question a Fenwick tree already answers.
The memory is the same every run; the ratio is not, because the Fenwick side is fast enough here to be noisy —
across runs it lands between about 7 and 14 ms, so the ratio moves between roughly 2× and 4× while the segment
tree sits at 26 to 28 ms. Either way the direction is settled: if sums are all you need, the Fenwick tree is the
right structure and this one is overkill.

What the extra buys is the third line: 200,000 range minimums, which the Fenwick tree cannot do at all.

## Choosing between them

- **Sums only, with point updates** → Fenwick tree. Shorter to write, half the memory, and several times faster.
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
