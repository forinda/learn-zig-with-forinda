---
title: "Lazy propagation"
description: "Updating a whole range as cheaply as reading one, by recording the change at a node and pushing it down only when something needs to look below, with the measured crossover."
group: "Range queries"
order: 4
step: 16-lazy-propagation
level: "hard"
---

# Lazy propagation

A segment tree changes one value in $\log n$. Add 1 to every value in a range of 500,000 and that is 500,000 walks —
worse than just looping over the array.

The way out is to not do the work.

## Recording instead of doing

When an update covers a node's **whole** range, record the pending change at that node and stop. The node's own
total can be corrected arithmetically without touching anything below it: adding $d$ to each of $k$ values raises
their sum by $d \times k$.

<<< @/code/projects/contests/steps/16-lazy-propagation/src/lazy.zig#apply

So the node's answer stays right while its children stay stale. Anything that later needs to look below the node
pushes the pending change down one level first, on the way past. A query that never looks below never pays.

That one line in `apply` — `delta * (hi - lo + 1)` — is the whole reason this works for sums. A different operation
needs a different version of it, and some operations have no version at all.

## The update

<<< @/code/projects/contests/steps/16-lazy-propagation/src/lazy.zig#addRange

Three cases, in order: the node is entirely outside the range, so stop; the node is entirely inside, so record and
stop; or it straddles, so push down and recurse. The middle case is the one that makes this fast, and it is the
only line that differs from an ordinary segment tree.

## What it buys

<<< @/code/projects/contests/steps/16-lazy-propagation/src/main.zig#compare

Twenty thousand updates, each over half the array:

```text
$ zig build run -Doptimize=ReleaseFast
20000 updates of 131072 values each
  touching every value      442.4 ms
  lazy tree                  12.39 ms
  36x faster, and both totals are 2621440000: agreed
```

The totals agreeing matters as much as the speed: both runs use the same seed, so they perform the same updates, and
20,000 × 131,072 is exactly 2,621,440,000.

## Where the crossover is

The saving comes entirely from not descending, so it depends on how wide the ranges are:

<<< @/code/projects/contests/steps/16-lazy-propagation/src/main.zig#width

```text
1000 updates, varying the width
     width   every value       lazy tree      ratio
         1        0.026 ms         0.341 ms       0.1x
        16        0.039 ms         0.382 ms       0.1x
      1024        0.466 ms         0.528 ms       0.9x
     65536       10.938 ms         0.864 ms      12.7x
    262144       43.359 ms         0.008 ms    5534.7x
```

**The left column grows with the width. The right one does not.**

Every row is **1000 updates**, so read the times as batches rather than as the cost of one. At width 1 the plain
loop is ten times faster — a single value is one memory write, against a walk down a tree. The crossover is around
a width of a thousand, and from there the gap opens without limit. The last row is the extreme case: each update
covers the whole array, so it stops at the root with one node touched, and all 1000 of them together take
0.008 ms.

This is [the hidden constant](/contests/budgets/05-the-hidden-constant) again, in a different costume. The better
complexity loses at small sizes, and the size where it starts winning is a thing you measure rather than derive.

## In the project

The exhaustive test is the one that would catch a push in the wrong place: at sizes 1, 2, 3, 7, 16 and 23, it
applies 120 random range updates, maintaining a plain array alongside, and after **each** update checks every range
against adding the array up directly.

There is also a test that pins the laziness itself rather than the answers:

```zig
t.addRange(0, 8, 5);
try testing.expectEqual(@as(i64, 5), t.pending[1]);   // recorded at the root
try testing.expectEqual(@as(i64, 40), t.rangeSum(0, 8)); // answered from the root, nothing pushed
try testing.expectEqual(@as(i64, 5), t.pending[1]);   // still there

try testing.expectEqual(@as(i64, 20), t.rangeSum(0, 4)); // now it must look below
try testing.expectEqual(@as(i64, 0), t.pending[1]);   // so the change moved down
```

Without that test, an implementation that pushed eagerly on every query would still be correct — and would be a
plain segment tree wearing a lazy array, which is the failure that matters here.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/16-lazy-propagation/src/lazy.zig [lazy.zig]
<<< @/code/projects/contests/steps/16-lazy-propagation/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/range-queries/04-lazy-propagation) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
