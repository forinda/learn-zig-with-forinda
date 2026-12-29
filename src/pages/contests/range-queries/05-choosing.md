---
title: "Choosing"
description: "Sparse tables answer an idempotent query in one comparison, and the measured trade against a segment tree: 5x faster queries, 8.8x slower build, 11x the memory, no updates at all."
group: "Range queries"
order: 5
step: 17-choosing
level: "standard"
---

# Choosing

Four structures, each better than the others at something. This page adds the fifth and then answers the question
the stage has been building towards: given a problem's constraints, which one?

## Sparse tables

A segment tree answers a minimum in $\log n$ steps. A **sparse table** answers it in one comparison, by giving up
updates entirely.

What makes it possible is that `min` is **idempotent**: `min(a, a) == a`. Seeing a value twice costs nothing. So any
range can be covered by exactly two blocks of the same power-of-two length — one anchored at each end — and they are
free to overlap in the middle as much as they like.

<<< @/code/projects/contests/steps/17-choosing/src/sparse.zig#query

A sum cannot do this. Overlapping two blocks double-counts the middle, which is why sums need a prefix table or a
tree. Idempotence is the whole price of admission, and it is why this structure serves minimum, maximum and gcd but
not addition.

The step makes the overlap explicit:

```zig
test "a range of three is covered by two blocks of two, which overlap in the middle" {
    const xs = [_]i64{ 9, 1, 9 };
    try testing.expectEqual(@as(i64, 1), t.query(0, 3));
}
```

The middle value is counted twice and the answer is still right.

## The trade, measured

```text
$ zig build run -Doptimize=ReleaseFast
segment tree and sparse table agree on 1000 ranges: yes

range minimum, 1000000 queries
                    build      queries        memory   updates
  segment tree       8.7 ms     133.5 ms          16 MB       yes
  sparse table      85.0 ms      25.5 ms         168 MB        no

queries: sparse table is 5.2x faster
build:   sparse table is 9.8x slower, and uses 11x the memory

The extra build pays for itself after about 707038 queries.
An update resets that count: the table is rebuilt and starts repaying from zero.
```

**About five times faster per query, ten times slower to build, eleven times the memory, and no updates ever.**

That break-even — about 707,000 queries — is the number worth carrying, with the caveat that it belongs to this
benchmark: a million values, this machine, these two implementations. Under those conditions a problem with
200,000 queries does not reach it, so a segment tree is the better choice even for a purely static minimum. A
problem with millions does. Change the array size or the value type and the number moves, which is the point of
measuring it rather than quoting it.

One update does not abolish that break-even, but it does reset it: the whole table has to be rebuilt, and the
queries after the rebuild start repaying it again from zero. So the real question is not whether there are updates
but **how many queries fall between them** — fewer than the break-even, and the table never gets to pay for
itself.

## The decision

Everything in this stage, as one table:

| Structure | Query | Point update | Range update | Memory | Needs |
| --- | --- | --- | --- | --- | --- |
| Prefix table | $O(1)$ | $O(n)$ | $O(n)$ | $n$ | an inverse |
| Fenwick tree | $O(\log n)$ | $O(\log n)$ | — | $n$ | an inverse |
| Segment tree | $O(\log n)$ | $O(\log n)$ | — | $2n$ | associativity |
| Lazy segment tree | $O(\log n)$ | $O(\log n)$ | $O(\log n)$ | $8n$ | associativity + an arithmetic fix |
| Sparse table | $O(1)$ | — | — | $n \log n$ | idempotence |

Read it as a sequence of questions:

1. **Do the values ever change?** No, and sums? Prefix table. No, and idempotent with very many queries? Sparse
   table.
2. **Point updates only, and sums?** Fenwick tree. Shortest to write, half the memory of the alternative.
3. **Point updates, no inverse?** Segment tree.
4. **Range updates?** Lazy segment tree, and check that your operation has an arithmetic fix.

Most problems stop at question 1 or 2. The last two pages exist because some do not.

## The thing worth remembering

Three of those five rows are faster than the others at something and unusable for everything else. The constraints
tell you which column matters, and reading them is cheaper than writing the wrong structure — which is the same
lesson [what fits](/contests/budgets/01-what-fits) opened the track with, arriving from a different direction.

## In the project

The two structures are checked against each other on a thousand random ranges before either is timed, and a test
pins their agreement on four specific ranges including the single-element one at the very end of the array, where an
off-by-one in the block arithmetic would show.

The exhaustive test runs sizes 1, 2, 3, 5, 8, 17, 32 and 33, checking every range against the obvious answer. The
`log2_int` the query depends on is floor-rounded, and a range whose length is one more than a power of two is where
that choice gets tested.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/17-choosing/src/sparse.zig [sparse.zig]
<<< @/code/projects/contests/steps/17-choosing/src/segment.zig [segment.zig]
<<< @/code/projects/contests/steps/17-choosing/src/main.zig [main.zig]
:::

Stage 3 ends here. [Practice: range queries](/contests/range-queries/practice) has six more problems, including the
one that uses a Fenwick tree for something that is not a sum at all.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/range-queries/05-choosing) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
