---
title: "When there is no formula"
description: "Fill a table backwards and read the pattern off it. The subtraction game {1,3,4} has a period of seven, and nothing about 1, 3 and 4 says so."
group: "Greedy and games"
order: 4
step: 58-losing-positions
level: "standard"
---

# When there is no formula

Nim had a formula. Most games do not, and the fallback is a definition applied in order:

- A position with no moves is **losing** for the player to move.
- A position is **winning** if some move leads to a losing position.
- A position is **losing** if every move leads to a winning position.

That is a recurrence, so it is [stage 6's loop](/contests/dynamic-programming/01-recurrences): fill a table from
the smallest position upwards, and each answer depends only on answers already filled. One array, two loops.

<<< @/code/projects/contests/steps/58-losing-positions/src/positions.zig#subtraction

## The table shows you the rule

```text
the subtraction game {1,2,3}, drawn
  pile   0  1  2  3  4  5  6  7  8  9  0  1  2  3  4  5  6  7  8  9  0
  verdict L  W  W  W  L  W  W  W  L  W  W  W  L  W  W  W  L  W  W  W  L
```

Every fourth entry is a loss, and the rule follows: whatever you take from a multiple of four, your opponent
takes the rest of the four and hands you another multiple. From anything else you can reach a multiple of four,
so you do.

That is the technique, and it is **not** the table. A table of a million entries is useless when the problem says
$10^{18}$ — but a table of a thousand usually *shows* you the rule, and once you can state the rule you can prove
it and drop the table.

```text
what the table shows, for several subtraction games
          allowed moves   period   losing remainders
  1                            2   0
  1 2                          3   0
  1 2 3                        4   0
  1 3 4                        7   0, 2
  2 3                          5   0, 1
  1 4 5                        8   0, 2
  2 3 5                        7   0, 1
  1 2 7                        3   0
```

`{1,3,4}` has a period of seven. **Nothing about the numbers 1, 3 and 4 says seven**, and no amount of staring
at the allowed moves produces it. The table does, in a thousand entries and a millisecond.

Look at the last row too: `{1,2,7}` has period 3, the same as `{1,2}`. The 7 never matters, because by the time
a pile is large enough to take 7 from, taking 1 or 2 already reaches a losing position.

## Why a period must exist

The answer at $k$ depends only on the previous $m$ entries, where $m$ is the largest allowed move. There are
finitely many windows of $m$ booleans, so some window recurs — and once a window recurs, everything after it
recurs too.

```text
does a period found in 1000 entries hold at 10 million?
          allowed moves   period   holds to 10000000   time to check
  1 2 3                        4                 yes           34 ms
  1 3 4                        7                 yes           18 ms
  2 3 5                        7                 yes           14 ms
  1 2 7                        3                 yes           13 ms
```

It holds, and the argument above says it must. The check is here anyway, because a pattern that held for a
thousand and broke at a million would invalidate the whole technique — and believing it without looking is how
people submit a wrong modulo.

## Two dimensions

<<< @/code/projects/contests/steps/58-losing-positions/src/positions.zig#stairs

```text
two piles: take one from either, or one from each
      0  1  2  3  4  5  6  7  8  9 10
   0  L  W  L  W  L  W  L  W  L  W  L
   1  W  W  W  W  W  W  W  W  W  W  W
   2  L  W  L  W  L  W  L  W  L  W  L
   3  W  W  W  W  W  W  W  W  W  W  W
   4  L  W  L  W  L  W  L  W  L  W  L
```

The losses sit exactly where both counts are even, and the picture says so before any argument does. Once seen,
the proof is one line: from even-even every move makes a count odd, and from anywhere else some move makes both
even.

**This is the order to work in.** Compute, look, conjecture, prove, then drop the table. Trying to find the rule
by thinking first is how an hour goes missing.

## In the project

The table is checked against the definition applied exponentially, for every pile up to 30.

More interesting: a test finds the period in a table of 200 entries and then checks it against a table of 800,
for 300 random games. The claim being tested is not that the period-finder works — it is that **a period found
in a short table continues**, which is the assumption the whole technique rests on and the one a contest answer
would be wrong about.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/58-losing-positions/src/positions.zig [positions.zig]
<<< @/code/projects/contests/steps/58-losing-positions/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/greedy-and-games/04-losing-positions) Quizzes on what you just read, a
snippet to predict, a bug to fix, and this step to build yourself.
:::
