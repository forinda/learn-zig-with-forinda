---
title: "Fenwick trees"
description: "Range sums that survive updates, in one array and twenty lines: the lowest-set-bit trick that makes both the update and the query about twenty steps, measured against rebuilding a prefix table."
group: "Range queries"
order: 2
step: 14-fenwick-trees
level: "standard"
---

# Fenwick trees

The prefix table answers a query in two reads and pays $O(n)$ per update. A **Fenwick tree** — also called a binary
indexed tree — gives up the two reads for about twenty, and gets updates at the same price. When updates are
anything but rare, that trade is not close.

It is also one of the shortest useful data structures there is: two loops of two lines each.

## One array, blocked by bits

Slot `i` holds the total of a block of values **ending** at `i`, and the block's length is the lowest set bit of
`i`. So slot 8 (binary `1000`) covers eight values, slot 12 (`1100`) covers four, and slot 7 (`0111`) covers one.

That single rule is what makes both operations work, and the arithmetic for it is one line:

<<< @/code/projects/contests/steps/14-fenwick-trees/src/fenwick.zig#lowbit

In two's complement, negating flips every bit and adds one, so `i` and `-i` agree on exactly one bit: the lowest
that was set in `i`. Written `0 -% i` so it does not trap on an unsigned value.

## The two loops

**To update**, every slot whose block covers this index must learn about the change. Adding the low bit walks
exactly those slots, each step jumping to the next larger block that contains the previous one:

<<< @/code/projects/contests/steps/14-fenwick-trees/src/fenwick.zig#add

**To read a prefix**, clearing the low bit each time walks down through the blocks that tile the prefix exactly
once each:

<<< @/code/projects/contests/steps/14-fenwick-trees/src/fenwick.zig#prefix

Both loops run once per set bit, so both are at most $\log_2 n$ steps. A test pins that: at $2^{20}$ values, the
index with every bit set visits exactly 20 slots.

The tree is 1-based because the trick needs a nonzero index — `lowBit(0)` is 0, and adding 0 forever is a hang
rather than a wrong answer.

## Measured against rebuilding

<<< @/code/projects/contests/steps/14-fenwick-trees/src/main.zig#mixed

Ten thousand operations over a million values, varying how many are updates:

```text
$ zig build run -Doptimize=ReleaseFast
 updates   queries    prefix table      Fenwick      ratio
       0     10000         0.20 ms      0.79 ms        0.3x
      10      9990        17.34 ms      0.95 ms       18.3x
     100      9900       162.56 ms      0.87 ms      187.4x
    1000      9000      1693.83 ms      0.83 ms     2030.8x
    5000      5000      9201.22 ms      0.87 ms    10531.1x
    9000      1000     17318.21 ms      0.93 ms    18569.4x
```

Read the first row and the second together, because between them is the whole decision.

**With no updates the prefix table wins** — 0.20 ms against 0.79 ms, nearly four times faster. Two reads beats
twenty, exactly as the last page said it would.

**One update in a thousand already turns it round**, by a factor of 18. By one in ten it is 2,000×, and the Fenwick
column barely moves across the entire table: 0.79 ms to 0.93 ms while the prefix column goes from 0.20 ms to 17,318
ms.

That flat column is the point. A Fenwick tree does not care about the mix.

## In the project

The structure is twenty lines and the tests are five times that, which is the right proportion for something later
steps will rely on.

The exhaustive test runs 200 random updates on a 32-element array and, after **each one**, checks every one of the
528 possible ranges against adding the values up directly. The slow version has no bit arithmetic in it to be wrong.

There is also a test that `fill` — building in one pass by letting each slot pass its total to its parent — produces
byte-for-byte the same tree as adding the values one at a time. Two ways of constructing the same thing agreeing is
the cheapest kind of evidence to collect.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/14-fenwick-trees/src/fenwick.zig [fenwick.zig]
<<< @/code/projects/contests/steps/14-fenwick-trees/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/range-queries/02-fenwick-trees) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
