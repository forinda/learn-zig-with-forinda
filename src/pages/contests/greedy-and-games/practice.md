---
title: "Greedy and games: practice"
description: "Six problems: three greedy, three games. Each greedy one names the swap that proves it; each game one says which of the three tools it needs and why the other two do not fit."
sidebar: "false"
step: 60-practice
---

# Greedy and games: practice

Six problems. Three greedy, three games.

Each greedy one names **the swap that proves it** — and if you cannot state the swap, you do not have an
algorithm, you have a guess. Each game one says **which of the three tools it needs** — the xor rule, a table,
or Grundy numbers — and why the other two do not fit. Choosing the tool is most of the work.

```text
$ cd code/projects/contests/steps/60-practice
$ zig build test
```

## 1. Unit jobs with deadlines

<<< @/code/projects/contests/steps/60-practice/src/problems.zig#deadlines

Sort by deadline and take each job that still fits. The swap, for the general version where jobs have lengths:
when a job will not fit, drop the **longest** job scheduled so far rather than refusing the new one. Swapping a
long job out for a short one never reduces the count and never makes a later deadline harder.

Here every job takes one unit, which makes the swap trivial and the answer a sort plus a counter. Cross-checked
against every subset of up to 10 jobs.

## 2. Boats

<<< @/code/projects/contests/steps/60-practice/src/problems.zig#boats

Two pointers from the ends. The heaviest person needs a boat regardless, and pairing them with the lightest who
fits is safe: if an optimal answer pairs the heaviest with someone else, swapping that someone for the lightest
keeps every pair legal, because the lightest fits anywhere the other did.

Cross-checked against trying **every pairing** of up to 8 people, 2,000 times.

## 3. Non-overlapping intervals

[Step 55](/contests/greedy-and-games/01-exchange)'s function, and the proof is there.

## 4. Nim at contest sizes

Piles of a billion stones. [Step 57](/contests/greedy-and-games/03-nim)'s rule, which is the only one of the
three tools that works at that size — a table would need a billion entries per pile and Grundy numbers for Nim
*are* the pile sizes.

## 5. Staircase Nim

<<< @/code/projects/contests/steps/60-practice/src/problems.zig#staircase

Stones sit on numbered stairs, and a move slides any number of stones from stair $i$ down to stair $i-1$. Stones
on stair 0 are out of play.

The answer is the nim-sum of the **odd-numbered stairs only**, and the even ones genuinely do not matter.

Why: a move from an odd stair to an even one is a Nim move on the odd-stair position. A move from an even stair
to an odd one *adds* to the odd position — which looks like it should break everything, but the opponent can
simply move those same stones down again, restoring the odd-stair nim-sum to what it was. So the even stairs are
a delaying tactic with no effect on the result.

Cross-checked against a game-tree search on small positions, which is the only way to believe the "do not
matter" claim.

## 6. Take 1, 2 or 3, from several piles

<<< @/code/projects/contests/steps/60-practice/src/problems.zig#mock

This is the one where choosing the tool is the problem. The win/lose table of
[step 58](/contests/greedy-and-games/04-losing-positions) cannot answer it — several piles means the position is
a multiset. The xor rule of step 57 does not apply directly either, since the moves are not Nim's.

[Grundy numbers](/contests/greedy-and-games/05-grundy) are the tool: the number of a pile of $k$ is $k \bmod 4$,
and the position is the exclusive-or of those. The test asserts the numbers really are $k \bmod 4$ before using
that fact, rather than taking it from the page.

## In the project

```text
$ zig build run -Doptimize=ReleaseFast
unit jobs done by their deadlines        3
boats for 50 50 70 80, limit 100         3
non-overlapping intervals                3
Nim with 10^9 and 10^9-1 stones          first player wins
staircase Nim, stairs 0 3 99             first player wins
  the same with stair 1 emptied           first player loses
take 1, 2 or 3 from piles of 10^18        first player wins
```

The two staircase lines are the ones to read together. Ninety-nine stones on stair 2 do not change the answer
either way — with three on stair 1 the first player wins, and with stair 1 empty they lose, whatever sits above
it.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/60-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/60-practice/src/main.zig [main.zig]
:::
