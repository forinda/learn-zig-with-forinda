---
title: "How far it agrees with the start"
description: "The Z function, where the saving is visible: a window already known to match. Linear proved by counting comparisons — at most 2n whatever the input."
group: "Strings"
order: 3
step: 45-z-function
level: "standard"
---

# How far it agrees with the start

`z[i]` is the length of the longest common prefix of the string and the string starting at `i`.

That is a different question from step 44's prefix function — "how far does position $i$ agree with the start"
rather than "what is the longest border" — and most problems are easier with one than with the other. It is also
the clearer of the two to derive, because **the thing being reused is visible**.

## The window

<<< @/code/projects/contests/steps/45-z-function/src/zfunc.zig#z

The window $[l, r)$ is the match furthest to the right found so far: `s[l..r]` equals `s[0..r-l]`.

Inside it, position $i$ corresponds to position $i - l$ of the start, so `z[i - l]` is **already known** — and is
correct here as long as it does not run past $r$. Past $r$ nothing is known, so comparisons start from scratch.

```text
the Z function of aabaabaaa
  a a b a a b a a a
  9 1 0 5 1 0 2 2 1
```

`z[3]` is 5: from position 3 the string reads `aabaa`, matching the first five, and stopping because `s[5]` is
`b` where `s[8]` is `a`. That sets the window to $[3, 8)$, and `z[4]` is then read off `z[1]` with no comparing
at all.

::: warning I wrote 4 here first
By eye, `aabaabaaa` from position 3 looks like it agrees for four characters. It agrees for five. The test is
what said so, and the page you are reading is the corrected one.
:::

## That it really is linear

Arguments about amortised bounds are easy to believe and easy to get wrong. Counting is better.

```text
character comparisons the Z function makes
        length   all one letter   two letters   90 symbols cycling
          1000              999          1577                 1898
         10000             9999         15651                19798
        100000            99999        156295               198798
       1000000           999999       1559650              1988798
```

Every column is at most about $2n$, whatever the input. A successful comparison pushes $r$ forward and $r$ never
goes back, so the comparisons that succeed are bounded by $n$ — and each position makes at most one that fails.

The all-one-letter column is exactly $n - 1$: every position is inside the window and every value is read off
without a single comparison. The hardest input for this algorithm is the one with the *least* structure, which
is the opposite of the scan's worst case in step 44.

## Counting distinct substrings

<<< @/code/projects/contests/steps/45-z-function/src/zfunc.zig#distinct

Add characters one at a time. When the string grows to `s[0..k]`, the new substrings are exactly the suffixes of
it that did not already appear — and the number that did appear is the largest Z value of the **reversed** prefix.

```text
how many distinct substrings a string has
        length   all one letter      two letters   90 cycling   most possible
           100              100             4499         4995            5050
           400              400            77272        31995           80200
          1600             1600          1265683       139995         1280800
```

All one letter gives exactly $n$, the fewest any string can have. Two random letters reach 99% of the maximum at
$n = 1600$, because random text repeats little.

And the last column cycles 90 symbols, so past 90 characters it repeats heavily and counts **fewer** distinct
substrings than two random letters. The alphabet size is not what decides this; the repetition is.

This is $O(n^2)$, fine to a few thousand. Past that, [step 47](/contests/strings/05-repeats) does the same count
in $O(n \log n)$ — and knowing which one the limit allows is the actual skill.

## In the project

Three cross-tests, each against a different independent answer: the Z function against comparing each suffix with
the start directly, pattern-finding against the obvious scan, and the substring count against collecting every
substring in a hash set.

The sentinel in `findAll` gets an assertion rather than a comment, because without it the Z values run past the
join and report a match spanning the boundary.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/45-z-function/src/zfunc.zig [zfunc.zig]
<<< @/code/projects/contests/steps/45-z-function/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/strings/03-z-function) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
