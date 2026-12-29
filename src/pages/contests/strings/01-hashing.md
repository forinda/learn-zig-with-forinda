---
title: "Hashing a string"
description: "Any substring as one number in constant time — and the one technique in this stage that can be wrong. The collision chance stated, measured, and the family of strings that breaks the common shortcut."
group: "Strings"
order: 1
step: 43-hashing
level: "warm-up"
---

# Hashing a string

A polynomial hash turns any substring into one number in constant time, after linear preparation. That makes
"are these two substrings equal?" a single comparison instead of a scan.

It is also the one technique in this stage that can be **wrong**. Everything else here is exact. The honest way
to teach it is to state the chance of a collision, then measure whether the measurement agrees.

## The prefix trick

<<< @/code/projects/contests/steps/43-hashing/src/hashing.zig#substring

$$\text{hash}(s[0..t]) = \text{hash}(s[0..f]) \cdot b^{\,t-f} + \text{hash}(s[f..t])$$

so rearranging gives the line in the code. This is exactly a prefix sum, with multiplication by a power of the
base standing in for the shift.

## What it buys, honestly

```text
comparing one 100000-character substring against 100000 others
  scanning           153.90 ms
  hashing              0.52 ms  (plus 4.04 ms to prepare)
  both say 100000 are equal, and hashing is 34x faster
```

That input is all one letter — the scan's **worst case**, where every comparison runs to the end.

On random text the scan stops at the first character and this gap disappears entirely. So what hashing buys is a
**guarantee**, not a speed-up on typical input. If you reach for it expecting the latter you will be
disappointed, and if you reach for it expecting the former you want the next section.

## The chance of being wrong

```text
how often two different strings share a hash
     strings hashed     birthday prediction       measured
            100000              0.00000000              0
           1000000              0.00000022              0
           4000000              0.00000347              0
```

The birthday bound: with $k$ values drawn from $m$, expect about $k^2/2m$ collisions. With $m = 2^{61}-1$, four
million strings expect one collision about every 288,000 runs.

**Zero measured is what that predicts, not evidence of safety.** A run finding none is the overwhelmingly likely
outcome either way, so the measurement confirms the arithmetic rather than the technique. The number to quote
when someone asks whether hashing is safe is not "it works" but "about $k^2/2m$, and here are $k$ and $m$."

## Why not let it wrap?

The common shortcut is to use $2^{64}$ as the modulus — that is, to let the arithmetic wrap and skip the
`u128` entirely. It is faster and it is **breakable**.

```text
two Thue-Morse strings of 4096 characters each
  they differ: yes
     base   modulus 2^64 (wrapping)      modulus 2^61 - 1
       31                  COLLIDE                differ
      131                  COLLIDE                differ
  1000003                  COLLIDE                differ
```

Thue-Morse strings — $t_0 = \texttt{a}$, and $t_{k+1}$ is $t_k$ followed by its complement — collide under
**every base** when the modulus is a power of two. Not a particular base, not a particular length: the whole
family.

So a contest with anti-hash tests will find them, and your solution fails on a case you cannot debug by reading
your code, because your code is right and your modulus is wrong. A prime modulus has no such family, which is the
whole reason for the `u128`.

## In the project

The cross-test checks both directions **separately**, because they are different claims with different
likelihoods. A hash can in principle report a position that is not a match; it cannot miss one, since equal
strings always hash equally. Conflating those two is how a hashing bug gets written off as "just a collision".

The project's files:

::: code-group
<<< @/code/projects/contests/steps/43-hashing/src/hashing.zig [hashing.zig]
<<< @/code/projects/contests/steps/43-hashing/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/strings/01-hashing) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
