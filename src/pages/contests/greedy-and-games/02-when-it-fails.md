---
title: "Where greedy quietly stops working"
description: "Taking the largest coin is right for everyday coins and wrong for 1, 3, 4 — and nothing about the algorithm says which. Sometimes a greedy choice does not cost extra; it makes the rest unsolvable."
group: "Greedy and games"
order: 2
step: 56-when-it-fails
level: "standard"
---

# Where greedy quietly stops working

The previous step proved a greedy choice correct. This one is about the problems where no such proof exists,
and — more useful — about how to tell before you have written anything.

## The same algorithm, two verdicts

<<< @/code/projects/contests/steps/56-when-it-fails/src/fails.zig#coins

```text
is taking the largest coin always right?
                       coins   right?   first amount where it is wrong
  1 5 10 25                   yes    -
  1 2 5 10 20 50              yes    -
  1 2 4 8 16                  yes    -
  1 3 4                       no     6
  1 7 10                      no     14
  1 15 25                     no     30
```

**Nothing about the algorithm says which row it lands in.** The everyday coins are canonical, which is exactly
why the idea feels obviously right — most people's intuition about making change was trained on a coin system
where greedy happens to work.

`1 3 4` breaks at 6: greedy takes 4 + 1 + 1, and the answer is 3 + 3.

## Worse than overspending

```text
greedy can also report no answer where one exists
        coins   amount        greedy    the truth
  3 5            6       no answer      2 coins
  3 5            9       no answer      3 coins
  4 6            8       no answer      2 coins
  2 7            6        3 coins      3 coins
```

Taking 5 from 6 leaves 1, which no coin covers. The greedy choice did not cost extra coins — **it made the rest
of the problem unsolvable.**

That is the distinction worth holding on to. A greedy choice can change what the remaining problem *is*, and
when it can, no exchange argument exists to be found. The swap in step 55 worked because the two jobs occupied
the same span either way, leaving the rest of the schedule untouched. Here, taking the largest coin changes
which coins remain useful.

## The knapsack, cut and uncut

<<< @/code/projects/contests/steps/56-when-it-fails/src/fails.zig#knapsack

```text
the greedy knapsack over 100000 random instances
  worse than optimal   14.6%
  average shortfall    12.4%
  worst shortfall      90.3%
  the worst instance   (w1 v3) (w11 v19) (w11 v31)
                       room 11: greedy 3, best 31
```

Taking the best value per weight is **exactly right when items can be cut**, and the exchange argument works:
swap any fraction of a worse-ratio item for the same weight of a better-ratio one. With whole items that swap is
unavailable, and the shortfall is not a rounding error — the worst instance loses 90% of the value.

Read that instance. Room for 11, and three items: a tiny one with the best ratio, and two heavy ones. Greedy
takes the tiny item, leaves 10 units of room, and nothing else fits. The right answer ignores the best ratio
entirely.

## The test to apply before writing anything

Not "does it pass my examples". The question is **can I write the swap?**

If you cannot write down the exchange that makes an optimal answer agree with the greedy choice, there is
probably no such exchange — and the reason is usually visible in the problem: the greedy choice changes what the
remaining problem is. When that happens, the answer is [stage 6's table](/contests/dynamic-programming/01-recurrences),
and it is in this step's code for comparison.

## In the project

Two claims about greedy coins are checked separately over 3,000 random coin systems, because they fail
differently: greedy never uses *fewer* coins than the optimum, and greedy finding any answer means one exists.
Greedy **failing** proves nothing — which is exactly the bug.

The knapsack test asserts `greedy <= best` on every instance, and that greedy is wrong on more than a tenth of
them. An inequality that holds by construction plus a frequency that does not: the first catches a broken
optimum, the second catches a test set too easy to be informative.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/56-when-it-fails/src/fails.zig [fails.zig]
<<< @/code/projects/contests/steps/56-when-it-fails/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/greedy-and-games/02-when-it-fails) Quizzes on what you just read, a
snippet to predict, a bug to fix, and this step to build yourself.
:::
