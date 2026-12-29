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

::: quiz A problem has a static array of a million values and 200,000 range-minimum queries, and the benchmark on
the page applies. Which structure?
- [ ] A sparse table: its queries are $O(1)$
- [x] A segment tree — the sparse table's extra build cost needs about 707,000 queries to repay
- [ ] A prefix table
- [ ] A lazy segment tree

The asymptotically better query does not reach its break-even at this many queries. That is the measurement, not a
guess.
:::

::: quiz What does a single update do to a sparse table?
- [ ] Costs $O(\log n)$, like the other trees
- [ ] Costs $O(n)$
- [x] Forces the whole $O(n \log n)$ table to be rebuilt, so the queries after it start repaying that cost again
  from zero
- [ ] Nothing: the table is independent of the values

An update does not abolish the break-even, it resets it. What matters is how many queries fall between updates:
fewer than the break-even and the table never pays for itself.
:::

::: quiz Sums with point updates, and nothing else. Which structure, and why not the more general one?
- [x] A Fenwick tree — half the memory, and several times faster than a segment tree for exactly this
- [ ] A segment tree, since it also handles minimums if the problem grows
- [ ] A prefix table, rebuilding on each update
- [ ] A lazy segment tree, for the range updates you might need

Generality you are not using is cost you are paying.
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

The two agree only when the **range length** is exactly a power of two — not when the array size is. An array of 8
still holds `query(0, 3)`, whose length is 3: the ceiling picks a block of 4, and `to - block` is `3 - 4`, which
underflows. Any exhaustive test catches it, because every size above 2 has a range whose length is not a power of
two.
:::

## Build it

```text
$ cd code/projects/contests/steps/17-choosing
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The run prints the whole trade: build time, query time, memory and whether updates are possible, for both
structures, plus the number of queries at which the sparse table's extra build cost is repaid. Your break-even will
differ; the shape should not.

### Exercise

Add a `SparseMax` alongside, then check whether `gcd` works in the same table. It is idempotent — `gcd(a, a) == a` —
so it should; confirm with the exhaustive test rather than by argument.

Then try `sum` in a sparse table and find out exactly how wrong it goes. Predict the answer for `{1, 1, 1}` over the
full range before you run it.

## Stretch

Stage 3 is five structures and one decision. These three attack the decision itself.

- **Find your own break-even.** The page says about 707,000 queries on this machine. Measure yours, then change the value
  type from `i64` to `i32` and measure again. Halving the memory moves the sparse table's build cost and its cache
  behaviour, and the break-even with it — report by how much, and say in advance which direction you expect.
- **Build the hybrid and find out what it gives up.** The two structures sit at opposite corners: the sparse table
  answers in $O(1)$ but must be rebuilt entirely after any change, and the segment tree is $O(\log n)$ for both.
  A natural attempt at both at once is to cut the array into blocks of size $b$, keep a sparse table over the block
  minima and a segment tree inside each block. Build it for minimums and check it exhaustively against the segment
  tree — then work out which of the two bounds it actually gives up, and measure what that costs. Whichever way you
  resolve the query across blocks, one of them goes; say which, and by how much.
- **Check the claim the whole stage rests on.** Every page here assumes the query cost is what dominates. Write a
  program that does nothing but allocate and build each of the five structures over $2^{24}$ values and report the
  peak memory. The lazy segment tree needs two `4n` buffers, `sums` and `pending`, which is `8n` of `i64` and
  exactly **1 GiB** at that size — and a memory limit a problem states is a constraint just like a time limit. Work
  out which of the five that rules out, and at what `n`.
