---
title: "Practice: dynamic programming"
description: "One problem per family, plus one that belongs to two: coins, stairs, common subsequences, palindromes, splitting a list, and counting by digit sum."
sidebar: "false"
---

# Practice: dynamic programming

Six problems on stage 6: one per family, plus one that belongs to two. For each one the exercise is the same,
and it is the stage's whole method:

1. **Write the recurrence down**, including what the state is and what each part of it is for.
2. **Say what the table costs** — cells, memory, time — before writing any loop.
3. **Then write the loop**, with the fill order read off the recurrence.

The scaffolds and tests are in `code/projects/contests/steps/36-practice`. Write each function in `problems.zig`
and run `zig build test` after each one.

## The problems

**1. Fewest coins** (knapsack family). The fewest coins making `amount`, with unlimited coins of each value. The
sweep goes **upwards**, because a coin may be used more than once — the opposite of
[step 31](/contests/dynamic-programming/01-recurrences)'s bag, and the same one-line difference. Some amounts
cannot be made at all, and saying so is part of the answer.

**2. Climbing stairs** (grid family, in one dimension). How many ways to climb `n` stairs taking 1, 2 or 3 at a
time, modulo `m`.

Three numbers, not a table: the recurrence reaches back three places, so three places is all it needs. Work out
why the modulus is in the statement before you look — the count passes $2^{64}$ at about $n = 90$, which is
[step 33](/contests/dynamic-programming/03-grids)'s overflow in a smaller costume.

**3. The longest common subsequence** (grid family, two strings). Two rows rather than a table, for the same
reason the grid needed one row: each cell reads only the row after it.

**4. Fewest inserts to make a palindrome** (interval family). Filled by increasing length, like
[step 34](/contests/dynamic-programming/04-intervals), because a range is answered in terms of shorter ones.

**5. Splitting a list into two equal halves** (subset family). The state is which totals are reachable, and a
`u64` per 64 totals makes the whole row one shift-and-or per item. The recurrence is the knapsack's; the bitset
is a loop detail — which is the distinction this stage keeps making.

**6. Counting by digit sum** (digit family). How many numbers from 0 to `limit` have digits adding to `want`.

No `started` flag is needed here, because a leading zero adds nothing to the sum and so changes no answer. That
is worth **checking rather than assuming** — the tests do, against counting one number at a time, and
[step 35](/contests/dynamic-programming/05-subsets) is why.

<details>
<summary>Reference solutions</summary>

Read these after you have solved each one, or after you are properly stuck.

::: code-group
<<< @/code/projects/contests/steps/36-practice/src/problems.zig [problems.zig]
:::

</details>

## A note on the cross-checks

Problem 1's check is a **breadth-first search**, not the recurrence written out as a recursion. Fewest coins is
a shortest path — each amount a node, each coin an edge of weight 1 — so a queue answers it, which is
[stage 4](/contests/shortest-paths/01-breadth-first)'s algorithm rather than a second copy of stage 6's loop.

That change was forced. The obvious check — the plain recursion — branches to about $4^{30}$ calls with a coin of
value 1 and an amount of 30, and hung the test suite until it was replaced. A different algorithm turned out to
be both faster and a stronger check, which is usually the way: a specification you can run is better than one you
can only read, and one that works differently is better than one that works the same.
