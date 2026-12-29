---
title: "Every impartial game is Nim"
description: "Check your understanding of why two won games can sum to a lost one, why the mex is the right function, and why Grundy's game has no known period."
group: "Greedy and games"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 59-grundy
competency: "I can find the winning move in an impartial game"
---

# Every impartial game is Nim

**Read first:** [Every impartial game is Nim](/contests/greedy-and-games/05-grundy) in Contests. This lesson
checks you understood it.

## Recall

::: quiz Two piles of 1 in the subtraction game {1,3,4} are each won alone, and the pair is lost. Why can a
win/lose table not produce that?
- [ ] Because the table is too small
- [x] Because won-or-lost for each part is not enough information — the numbers are equal and cancel, and
  "winnable" does not record which number
- [ ] Because the piles are the same size
- [ ] Because the game has no period

The information a win/lose table throws away is exactly what the sum needs.
:::

::: quiz Why is the Grundy number the *minimum excluded* value of the options' numbers?
- [ ] Because it is easy to compute
- [x] Because a Grundy number must let you move to any smaller number (so the opponent cannot escape) and not to
  the same number (so you cannot stall) — the mex is the smallest value with both properties
- [ ] Because the maximum would overflow
- [ ] Because zero must mean lost

And zero meaning a lost position then follows rather than being imposed.
:::

::: quiz Why is a win/lose table "not even the right shape" for Grundy's game?
- [ ] Because the piles are too large
- [x] Because its positions are multisets of piles — a single-pile table cannot answer a multi-pile question, and
  splitting creates piles
- [ ] Because the game has no losing positions
- [ ] Because the moves are not subtractions

Which is why the Grundy numbers are the only tool that fits it.
:::

::: quiz Nim's own Grundy number for a pile of $k$ is $k$. What does that tell you about step 57?
- [ ] That Nim is a special case worth memorising
- [x] That step 57's exclusive-or rule was the general rule all along — every impartial game reduces to Nim, and
  Nim's numbers are just the pile sizes
- [ ] That the mex is unnecessary for Nim
- [ ] That Nim has no period

Which is why the combining rule needed nothing new.
:::

## Predict

::: quiz The project derives Nim's numbers from the mex definition and asserts they equal the pile sizes. Why is
that test worth having?

- [x] Because it pins the theorem's consistency with step 57 in code rather than in prose — if the mex
  implementation were subtly wrong, this is the test that would catch it on the one game whose answer is known
  independently
- [ ] Because Nim is the hardest case
- [ ] To check for overflow
- [ ] Because the pile sizes might differ

A claim made only in a comment is a claim nothing checks.
:::

## Fix it

::: quiz This `mex` compiles and is wrong. On what input?

```zig
pub fn mex(values: []const u64) u64 {
    var seen: [64]bool = @splat(false);
    for (values) |v| seen[v] = true;
    for (seen, 0..) |s, i| {
        if (!s) return i;
    }
    return seen.len;
}
```

- [ ] An empty slice
- [x] Any value of 64 or more — `seen[v]` indexes out of bounds, which panics in a safe build and corrupts
  memory in a fast one
- [ ] A slice with duplicates
- [ ] A slice containing zero

The bound check `if (v < seen.len)` is what the correct version has. It looks like defensive clutter until you
notice that Grundy numbers of a sum are exclusive-ors, which can exceed any fixed bound you assumed from the
numbers themselves.
:::

## Build it

```text
$ cd code/projects/contests/steps/59-grundy
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The sum rule is checked against a search of the **combined** game tree, and Grundy's game against a search on
the real multiset game.

### Exercise

Compute the Grundy numbers of Grundy's game to 10,000 and look for a period yourself. You will not find one —
the point is to see what "no period is known" looks like from the inside, and to notice that your period-finder
reports nothing rather than reporting something wrong.

Then take **Kayles**: a row of $n$ pins, and a move knocks out one pin or two adjacent pins, splitting the row.
Compute its Grundy numbers and find the period. It exists, it starts after a preamble, and the preamble is
longer than you will guess.

## Stretch

Write the Grundy numbers for a game whose moves depend on the position in a way that makes the options list
unbounded — say, a pile of $n$ may be reduced to any $d$ that divides $n$. The mex still works, but the fixed
`seen` array does not, and deciding what to do about that is the exercise.

Then handle the case the theorem does *not* cover: a **partisan** game, where the two players have different
moves available. Find out what Sprague–Grundy requires and say in one sentence which of its hypotheses such a
game breaks. Knowing the boundary of a theorem is worth as much as knowing the theorem.
