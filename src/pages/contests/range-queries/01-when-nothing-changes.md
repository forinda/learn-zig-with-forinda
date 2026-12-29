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

adding up each range     8206.47 ms
building the table          4.19 ms
then 100000 queries      1.7071 ms

4807x faster, once the table is paid for
```

A hundred thousand range queries over a million values: **8.2 seconds** adding them up each time, **1.7
milliseconds** with the table. The table itself costs 4.19 ms to build, and each query it replaces saves about
0.082 ms, so it has paid for itself after about **51 queries** — a hundred queries save 8.2 ms against a 4.19 ms
build.

## What it costs

Now change one value. The running totals behind it are all wrong, and fixing them means rebuilding — $O(n)$ for a
single element.

<<< @/code/projects/contests/steps/13-when-nothing-changes/src/main.zig#updates

```text
now with updates mixed in: each one invalidates the table
  updates    rebuilds cost   queries cost      total
        1            0.7 ms      1.7071 ms        2.4 ms
       10            7.2 ms      1.7071 ms        8.9 ms
      100           63.0 ms      1.7071 ms       64.7 ms
     1000          495.7 ms      1.7071 ms      497.4 ms

100000 queries saved 8205 ms; a rebuild costs 0.50 ms
so the table stops paying at about 16550 updates against 100000 queries.
That ratio is against adding each range up, not against a tree: see step 14.
```

That last line is the useful one, and it is computed by the program rather than asserted by me — an earlier draft of
this page claimed a thousand updates already cost more than the queries saved, and the numbers say otherwise by a
wide margin. The figure moves a little between runs, because it divides one measured time by another; 15,000 to
17,000 is the range this machine gives.

**About one update per six queries** is where rebuilding a prefix table stops beating the obvious alternative of
adding each range up from scratch. Note what that is and is not: the comparison in the program is against brute
force, not against the structures on the pages that follow. A prefix table can be ahead of brute force and well
behind a Fenwick tree at the same time, and the next page measures exactly that.

## Reading the ratio off the constraints

This is the part worth taking away. A problem that says "$q$ queries, no updates" is asking for a prefix table and
nothing cleverer. A problem that interleaves updates with queries is not, and how many updates there are decides
how much machinery is justified:

- **No updates at all**: prefix table. Two reads, and nothing on the following pages beats that.
- **Any updates at all**: the rest of this stage. The threshold measured above is the point where rebuilding stops
  beating brute force; the point where a Fenwick tree starts beating rebuilding is far lower, and the next page
  puts it at **one update in a thousand**.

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
