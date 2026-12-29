---
title: "Every impartial game is Nim"
description: "A win/lose table cannot answer a game made of parts: two won games can sum to a lost one. Grundy numbers can, and the rule for combining them is the exclusive-or unchanged."
group: "Greedy and games"
order: 5
step: 59-grundy
level: "hard"
---

# Every impartial game is Nim

[Step 58](/contests/greedy-and-games/04-losing-positions) answered "does the player to move win" for one game.
That is not enough for a game made of several **independent parts** — several piles, several heaps, several
boards — and the reason is sharper than it first looks.

## What a win/lose table cannot say

```text
two piles of the same game, and what a win/lose table cannot tell you
        piles   each alone      numbers   together
   1 and  1     both won      1    1       lost
   1 and  3     both won      1    1       lost
   3 and  3     both won      1    1       lost
   5 and  6     both won      3    2        won
   2 and  7    both lost      0    0       lost
   4 and 11     both won      2    2       lost
```

Read row one. **Two won games summing to a lost one.** Each pile is winnable alone, and the pair is lost.

Knowing only won-or-lost for each part cannot produce that answer, and no amount of careful reasoning about
won-and-won will. The information a win/lose table throws away is exactly what the sum needs.

## The number

<<< @/code/projects/contests/steps/59-grundy/src/grundy.zig#mex

The **Sprague–Grundy theorem**: each position of an impartial game has a number, and a position made of
independent parts behaves exactly like a Nim position whose pile sizes are those numbers.

The number of a position is the **mex** — the minimum excluded value — of the numbers of its options. Why mex
and not something else: a Grundy number has to satisfy two things. From a position with number $g$ you can move
to one with any smaller number, so an opponent cannot escape downward; and you cannot move to another position
with number $g$, so you cannot stall. The mex is exactly the smallest value with both properties — everything
below it appears among the options, and it itself does not.

A number of **zero** means a lost position, which is how this generalises step 58 rather than replacing it.

<<< @/code/projects/contests/steps/59-grundy/src/grundy.zig#subtraction

```text
Grundy numbers for the subtraction game {1,3,4}
  pile   0  1  2  3  4  5  6  7  8  9  0  1  2  3  4  5  6  7  8  9
  number 0  1  0  1  2  3  2  0  1  0  1  2  3  2  0  1  0  1  2  3
```

The zeros sit at 0 and 2 mod 7, which is exactly step 58's answer for this game. **The other values are the new
information**: a 1 and a 2 are both wins on their own and cancel in a sum.

<<< @/code/projects/contests/steps/59-grundy/src/grundy.zig#sum

Combining them is [step 57](/contests/greedy-and-games/03-nim)'s exclusive-or, unchanged. Nothing new to learn:
a Nim pile of $k$ can move to any smaller pile, so its number is $\text{mex}\{0..k-1\} = k$, and the theorem
says every impartial game reduces to that. **Step 57's rule was the general one all along.**

## A game where the table is the answer

<<< @/code/projects/contests/steps/59-grundy/src/grundy.zig#split

```text
Grundy's game: split a pile into two UNEQUAL parts
  pile   0  1  2  3  4  5  6  7  8  9  0  1  2  3  4  5  6  7  8  9
  number 0  0  0  1  0  2  1  0  2  1  0  2  1  3  2  1  3  2  4  3
  11 of the first 61 piles have number zero, so most single piles are winnable.
```

A move splits a pile into two unequal non-empty parts, and a player unable to move loses. The positions are
*multisets* of piles, so a single-pile win/lose table is not even the right shape for the question. The Grundy
numbers are, because the parts are independent: a split's value is the exclusive-or of the two parts' numbers.

**No period is known for this game.** It has been computed to many millions of entries without one appearing,
and whether it is eventually periodic is an open question. So here the table *is* the answer — and the numbers
are what make a multi-pile position answerable at all.

## What the numbers buy

```text
a position made of several piles, two ways
                     piles     search   numbers   agree       search time
  4 5                          wins      wins     yes          0.002 ms
  6 7 8                        wins      wins     yes          2.200 ms
  8 9 10                      loses     loses     yes        339.015 ms
  9 10 11                      wins      wins     yes       1123.978 ms
  100 150 200            numbers 0 1 2, so the player to move wins
```

The last row is instant and the search would never reach it. Three numbers looked up in a table and
exclusive-ored together — the theorem's whole claim, used.

## In the project

The Grundy sum is checked against a search of the **combined** game tree over 2,000 multi-pile positions — not
each pile separately, which would prove nothing about the sum. That reference memoises by position, which costs
nothing in generality: the recursion still never mentions a Grundy number.

Grundy's game gets the harder version: the reference works on the real multiset game, growing the pile list as
splits happen, so it tests the theorem's actual claim rather than a single-pile approximation of it. It is also
the one cross-check that **cannot** be memoised by a fixed table — splitting grows the pile list, so there is no
bounded position space to index — and it therefore pays the full exponential cost. Its piles are smaller for
that reason, and the code says so.

There is also a test deriving Nim's own numbers from the mex definition and asserting they equal the pile sizes.
That is the theorem's consistency with step 57, pinned rather than asserted in prose.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/59-grundy/src/grundy.zig [grundy.zig]
<<< @/code/projects/contests/steps/59-grundy/src/main.zig [main.zig]
:::

Stage 10 ends here, and so does the Contests track. [Practice: greedy and
games](/contests/greedy-and-games/practice) has six more problems, including staircase Nim — where half the
stairs genuinely do not matter.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/greedy-and-games/05-grundy) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
