---
title: "When nothing changes"
description: "Prefix sums revisited as the baseline for the whole stage: the fastest possible answer to a range query, the worst possible answer to an update, and where the break-even actually falls."
group: "Range queries"
order: 1
step: 13-when-nothing-changes
level: "warm-up"
---

# When nothing changes

Part 5 built [prefix sums](/guide/data-structures/26-prefix-sums-and-sliding-windows) already. This stage starts
there deliberately, because it is both the best and the worst structure in the stage, and knowing which it is
depends entirely on one ratio in the constraints.

## The baseline

Store the running total, one entry longer than the input:

<<< @/code/projects/contests/steps/13-when-nothing-changes/src/prefix.zig#build

That extra entry is worth the memory. With `out[0] = 0`, a range sum is two reads and a subtraction with no special
case for a range that starts at the beginning:

<<< @/code/projects/contests/steps/13-when-nothing-changes/src/prefix.zig#query

Nothing in this stage will beat two reads. That is the bar everything else is measured against.

## What it buys

<<< @/code/projects/contests/steps/13-when-nothing-changes/src/main.zig#compare

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, 1048576 values

same answer both ways: yes

adding up each range      9020.77 ms
building the table           4.91 ms
then 100000 queries         1.6181 ms

5575x faster, once the table is paid for
```

A hundred thousand range queries over a million values: **9 seconds** adding them up each time, **1.6 milliseconds**
with the table. The table itself costs 4.9 ms to build, which is repaid roughly a thousand times over by the first
hundred queries.

## What it costs

Now change one value. The running totals behind it are all wrong, and fixing them means rebuilding — $O(n)$ for a
single element.

<<< @/code/projects/contests/steps/13-when-nothing-changes/src/main.zig#updates

```text
now with updates mixed in: each one invalidates the table
  updates    rebuilds cost   queries cost      total
        1            0.9 ms      2.1336 ms        3.0 ms
       10            8.0 ms      2.1336 ms       10.1 ms
      100          108.9 ms      2.1336 ms      111.1 ms
     1000         1022.5 ms      2.1336 ms     1024.7 ms

100000 queries saved 10024 ms; a rebuild costs 1.02 ms
so the table stops paying at about 9803 updates against 100000 queries.
```

That last line is the useful one, and it is computed by the program rather than asserted by me — an earlier draft of
this page claimed a thousand updates already cost more than the queries saved, and the numbers say otherwise by a
factor of nine.

**About one update per ten queries** is where a prefix table stops being the right answer. Above that ratio it is
still the best thing in the stage; below it, read on.

## Reading the ratio off the constraints

This is the part worth taking away. A problem that says "$q$ queries, no updates" is asking for a prefix table and
nothing cleverer. A problem that interleaves updates with queries is not, and the number of updates tells you how
much machinery is justified:

- **No updates at all**: prefix table. Two reads.
- **Rare updates** — fewer than about one per ten queries: still a prefix table, rebuilding.
- **Anything more**: the rest of this stage.

## In the project

The test that matters here is the exhaustive one: every range of every random array, checked against adding the
range up directly. That is $O(n^2)$ ranges on a 40-element array, which is cheap and leaves nowhere for an
off-by-one to hide.

There is also a test asserting the prefix table itself goes negative on an array with negative values — it holds
`i64` rather than a count, and a signed running total is the kind of thing that only breaks on the input you did
not try.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/13-when-nothing-changes/src/prefix.zig [prefix.zig]
<<< @/code/projects/contests/steps/13-when-nothing-changes/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/range-queries/01-when-nothing-changes) Quizzes on what you just read, a
snippet to predict, a bug to fix, and this step to build yourself.
:::
