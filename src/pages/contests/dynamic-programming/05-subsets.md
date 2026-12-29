---
title: "Sets and digits"
description: "Two families where the state is not a place in the input: a set of things already done, and a position in a number's digits — with the bug that leading zeros caused and the flag that fixed it."
group: "Dynamic programming"
order: 5
step: 35-subsets
level: "hard"
---

# Sets and digits

In the first four families the state was a place in the input: an item number, a position, a cell, a range. Here
it is neither. It is a **description of what has happened so far**, and recognising that is the whole
difficulty.

## A set of things already done

Visit every one of $n$ places exactly once, starting and ending at place 0, as cheaply as possible.

<<< @/code/projects/contests/steps/35-subsets/src/subsets.zig#bitmask

The state is the set of places already visited, plus where you are now. A set of up to 20 places fits in a
`u32`, one bit each, which is what makes the table addressable at all.

Note the loop order, and where it comes from: sets are filled in **decreasing** order, because `done | bit(next)`
is always numerically larger than `done`. Same reasoning as the interval family — read the dependency off the
recurrence and pick the order that satisfies it.

## The wall, which is sharp

<<< @/code/projects/contests/steps/35-subsets/src/main.zig#wall

```text
$ zig build run -Doptimize=ReleaseFast
a tour over n places: what the table costs
   n        cells       memory          steps
  10        10240          0 MB         102400
  15       491520          3 MB        7372800
  18      4718592         36 MB       84934656
  20     20971520        160 MB      419430400
  22     92274688        704 MB     2030043136
  25    838860800       6400 MB    20971520000
```

Twenty is the usual ceiling and the table is why. Each extra place doubles the memory and more than doubles the
work, so there is no gentle slope to ride down — 20 is 160 MB and 22 is 704 MB.

**A problem saying $n \le 20$ is telling you which family it belongs to.** That is a genuinely useful reading
skill: unusual, small limits are the problem setter naming the technique.

## What it buys

<<< @/code/projects/contests/steps/35-subsets/src/main.zig#tour

```text
the cheapest tour, two ways
   n      every order         bitmask      ratio
   8           0.10 ms       0.038 ms          3x
  10           8.34 ms       0.225 ms         37x
  12         971.35 ms       1.201 ms        809x
  20     19! orders            695 ms   tour costs 185
```

At 12 places, trying every order takes a second and the table takes a millisecond. At 20 the table takes 695 ms
and there are $1.2 \times 10^{17}$ orders — the table asks $2^{20} \times 20$ questions instead, which is twenty
million.

## A position in the digits

How many numbers from 0 to `limit` have no two equal digits next to each other?

<<< @/code/projects/contests/steps/35-subsets/src/subsets.zig#digits

Two flags, and both were learned the hard way:

**`free`** — whether the number built so far is already strictly below `limit`'s prefix. While it still matches,
the next digit is capped. Leave this out and the count is simply wrong.

**`started`** — whether a non-zero digit has been written yet. This one I got wrong first. Short numbers are
padded with leading zeros, so without the flag the number 0 is written as `00` and **fails its own no-repeat
test**: `countNoRepeats(19)` came out as 18 instead of 19.

That is not a corner case to patch afterwards. It is what the state has to say in order to be a state at all —
the recurrence was incomplete, and the test caught it because the test counted one number at a time and compared.

## Why this family exists

<<< @/code/projects/contests/steps/35-subsets/src/main.zig#digits

```text
numbers with no two equal digits in a row, up to a limit
                limit            count      digits   table cells
                 1000              820           4           176   0.0033 ms
              1000000           597871           7           308   0.0080 ms
           1000000000        435848050          10           440   0.0055 ms
  1000000000000000000   168856464709124011          19           836   0.0137 ms
```

Nineteen digits, **836 cells**, and well under a millisecond for a limit of $10^{18}$. Counting them one at a
time would take about 30 years at a billion a second.

The table's size follows the number of **digits**, never the number itself — which is the only reason the
question is answerable at all. Check the first row by hand: 10 single-digit numbers, $9 \times 9 = 81$
two-digit, $9 \times 9 \times 9 = 729$ three-digit, and 1000 itself fails. That is 820.

## In the project

The tour is checked against trying every order on 200 random graphs up to 8 places.

The digit counter is checked against counting one number at a time, for twelve limits up to 523,456 — slow, but
far enough to be convincing, and it is what caught the leading-zero bug. There is also a test pinning the `free`
flag: `countNoRepeats(20)` must be 20, and dropping the flag gives 29.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/35-subsets/src/subsets.zig [subsets.zig]
<<< @/code/projects/contests/steps/35-subsets/src/main.zig [main.zig]
:::

Stage 6 ends here. [Practice: dynamic programming](/contests/dynamic-programming/practice) has one problem per
family, plus one that belongs to two.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/dynamic-programming/05-subsets) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
