---
title: "When there is no formula"
description: "Check your understanding of why a subtraction game must be periodic, why {1,2,7} has period 3, and the order to work in: compute, look, conjecture, prove, drop the table."
group: "Greedy and games"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 58-losing-positions
competency: "I can find the winning move in an impartial game"
---

# When there is no formula

**Read first:** [When there is no formula](/contests/greedy-and-games/04-losing-positions) in Contests. This
lesson checks you understood it.

## Recall

::: quiz Why must a subtraction game's win/lose table eventually repeat?
- [ ] Because the piles are finite
- [x] Because the answer at $k$ depends only on the previous $m$ entries, where $m$ is the largest allowed move —
  there are finitely many such windows, so one recurs, and then everything after it does
- [ ] Because the losing positions are multiples
- [ ] It need not; it happens to for these games

Which is why reading a period off a short table is sound rather than hopeful.
:::

::: quiz `{1,2,7}` has period 3, the same as `{1,2}`. What does that mean?
- [ ] The table was computed wrongly
- [x] That the 7 never matters — by the time a pile is large enough to take 7 from, taking 1 or 2 already reaches
  a losing position
- [ ] That 7 is prime
- [ ] That the period finder stopped early

A move being available is not the same as a move being useful.
:::

::: quiz What is the technique, if not the table?
- [ ] Computing a large enough table
- [x] Compute a small table, read the rule off it, prove the rule, then drop the table — a million entries is
  useless at $10^{18}$, but a thousand usually shows you the rule
- [ ] Memoising the search
- [ ] Finding a formula first

Trying to find the rule by thinking first is how an hour goes missing.
:::

::: quiz The two-pile game's losses sit where both counts are even. What is the proof, once you have seen the
picture?
- [ ] Induction on the sum
- [x] From even-even every move makes a count odd; from anywhere else some move makes both even — one line, and
  the picture is what suggested it
- [ ] The nim-sum of the two counts
- [ ] There is no short proof

Which is the order the step argues for: compute, look, conjecture, prove.
:::

## Predict

::: quiz `findPeriod` checks from index `max_move` onwards rather than from 0. Why?

- [x] Because the start of the table can differ from the steady pattern — positions smaller than the largest
  allowed move have fewer options, so their verdicts need not follow the eventual period
- [ ] To make it faster
- [ ] Because index 0 is always a loss
- [ ] To avoid reading out of bounds

A period finder that insisted on matching from 0 would report "no period" for games that are perfectly periodic
after a short preamble — and those are common.
:::

## Fix it

::: quiz This fills the table and is wrong. Where?

```zig
for (1..win.len) |k| {
    win[k] = false;
    for (allowed) |a| {
        if (a <= k and win[k - a]) {
            win[k] = true;
            break;
        }
    }
}
```

- [ ] The loop should start at 0
- [x] It tests `win[k - a]` instead of `!win[k - a]` — a position is winning if some move leads to a **losing**
  one, and this says winning if some move leads to a winning one
- [ ] The `break` is wrong
- [ ] `a <= k` should be `a < k`

The inverted condition still produces a plausible-looking table of Ws and Ls, and for `{1}` it even gets the
right answer by accident. The cross-check against the definition is what catches it.
:::

## Build it

```text
$ cd code/projects/contests/steps/58-losing-positions
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

A test finds the period in 200 entries and checks it against 800, for 300 random games — the claim the whole
technique rests on.

### Exercise

Find a subtraction game whose period is longer than ten, and say how you searched for it. Then find one whose
preamble — the non-periodic start — is longer than its period, and explain what makes a preamble long.

Then take the two-pile game and change the moves to "one from either pile, or two from one pile". Compute the
table, state the rule, and prove it. If the picture does not suggest a rule, say so: a game with no visible
pattern is the honest outcome and the reason [step 59](/contests/greedy-and-games/05-grundy) exists.
