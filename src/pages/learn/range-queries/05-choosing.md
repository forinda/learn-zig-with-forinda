---
title: "Choosing"
description: "Check your understanding of why idempotence lets blocks overlap, where the sparse table's break-even falls, and which structure each kind of constraint calls for."
group: "Range queries"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 17-choosing
competency: "I can choose between a Fenwick tree, a segment tree and a sparse table"
---

# Choosing

**Read first:** [Choosing](/contests/range-queries/05-choosing) in Contests. This lesson checks you understood it.

## Recall

::: quiz Why may a sparse table's two blocks overlap?
- [ ] Because the blocks are powers of two
- [x] Because `min` is idempotent — seeing a value twice gives the same answer as seeing it once
- [ ] Because the overlap is always exactly one value
- [ ] Because the table stores every block length

A sum would double-count the overlap, which is why sums cannot use this structure.
:::

::: quiz A problem has a static array and 200,000 range-minimum queries. Which structure?
- [ ] A sparse table: its queries are $O(1)$
- [x] A segment tree — the sparse table's extra build cost needs about 710,000 queries to repay
- [ ] A prefix table
- [ ] A lazy segment tree

The asymptotically better query does not reach its break-even at this many queries. That is the measurement, not a
guess.
:::

::: quiz What does a single update do to a sparse table?
- [ ] Costs $O(\log n)$, like the other trees
- [ ] Costs $O(n)$
- [x] Forces the whole $O(n \log n)$ table to be rebuilt, so the break-even is never reached
- [ ] Nothing: the table is independent of the values

It is a structure for arrays that do not change, and that is not a limitation to work around.
:::

::: quiz Sums with point updates, and nothing else. Which structure, and why not the more general one?
- [x] A Fenwick tree — half the memory and 2.22× faster than a segment tree for exactly this
- [ ] A segment tree, since it also handles minimums if the problem grows
- [ ] A prefix table, rebuilding on each update
- [ ] A lazy segment tree, for the range updates you might need

Generality you are not using is cost you are paying, measured at 2.22× here.
:::

## Predict

::: quiz A sparse table over 9 values is asked `query(0, 9)`. The largest power of two fitting in 9 is 8. Which two
blocks are combined?

- [x] The block of 8 starting at 0, and the block of 8 starting at 1 — they overlap in 7 values
- [ ] The block of 8 at 0 and a block of 1 at 8
- [ ] Two blocks of 4, at 0 and at 5
- [ ] A single block of 9

`to - block` is `9 - 8 = 1`. Seven of the nine values are counted twice, and for a minimum that changes nothing.
:::

## Fix it

::: quiz This `query` uses the ceiling of the log instead of the floor. What breaks?

```zig
const k = std.math.log2_int_ceil(usize, to - from);
const block = @as(usize, 1) << @intCast(k);
return @min(self.table[k][from], self.table[k][to - block]);
```

- [ ] Nothing: the blocks still cover the range
- [x] The block is now longer than the range, so it reads values outside it — and `to - block` can underflow when
  the range starts near 0
- [ ] It reads the wrong level of the table
- [ ] It is correct but slower

For a range whose length is exactly a power of two the two agree, so every test at sizes 2, 4, 8 and 16 passes. The
exhaustive test's sizes 3, 5, 17 and 33 are what catch it.
:::

## Build it

```text
$ cd code/projects/contests/steps/17-choosing
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The run prints the whole trade: build time, query time, memory and whether updates are possible, for both
structures, plus the number of queries at which the sparse table's extra build cost is repaid. Your break-even will
differ from 710,422; the shape should not.

### Exercise

Add a `SparseMax` alongside, then check whether `gcd` works in the same table. It is idempotent — `gcd(a, a) == a` —
so it should; confirm with the exhaustive test rather than by argument.

Then try `sum` in a sparse table and find out exactly how wrong it goes. Predict the answer for `{1, 1, 1}` over the
full range before you run it.

## Stretch

Stage 3 is five structures and one decision. These three attack the decision itself.

- **Find your own break-even.** The page says 710,422 queries on this machine. Measure yours, then change the value
  type from `i64` to `i32` and measure again. Halving the memory moves the sparse table's build cost and its cache
  behaviour, and the break-even with it — report by how much, and say in advance which direction you expect.
- **Build the thing the table does not have.** There is a structure with $O(1)$ queries *and* $O(\log n)$ updates for
  idempotent operations: a sparse table over blocks, with a segment tree above them. Build it for minimums, check it
  against the segment tree exhaustively, and then measure whether it actually beats either on any realistic mix.
  Report honestly if it does not — that result is worth as much as the other.
- **Check the claim the whole stage rests on.** Every page here assumes the query cost is what dominates. Write a
  program that does nothing but allocate and build each of the five structures over $2^{24}$ values and report the
  peak memory. A lazy segment tree at `4n` of `i64` is half a gigabyte at that size, and a memory limit a problem
  states is a constraint exactly like a time limit. Work out which of the five that rules out, and at what `n`.
