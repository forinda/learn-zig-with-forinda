---
title: "Strings: practice"
description: "Six problems on rotations, borders, palindromes and repeated substrings. Four could be solved by hashing, and three of those are better solved exactly."
sidebar: "false"
step: 48-practice
---

# Strings: practice

Six problems. Each names a tool, and the difficulty is in picking it: **four of these could be solved by hashing,
and three of those are better solved exactly.**

The tests are the problem statements. Write the function, run `zig build test`, and compare with the reference
solution only after yours passes.

```text
$ cd code/projects/contests/steps/48-practice
$ zig build test
```

## 1. Rotations

Is `b` a rotation of `a`?

<<< @/code/projects/contests/steps/48-practice/src/problems.zig#rotation

`b` is a rotation of `a` exactly when `b` occurs in `a + a`. One line of insight and then step 44's matcher,
which is the shape most of these problems have.

Checked against rotating the string by every amount, for 2,000 random pairs.

## 2. Every border

Every length that is both a prefix and a suffix of `s`, longest first.

<<< @/code/projects/contests/steps/48-practice/src/problems.zig#borders

Follow the chain: `border[n-1]`, then `border[that - 1]`, and so on. Each step gives the next shorter border,
because **the longest border of a border is the next longest border of the whole.** That sentence is the entire
problem.

## 3. Characters to add for a palindrome

The fewest characters to add to the **end** of `s` to make it a palindrome.

<<< @/code/projects/contests/steps/48-practice/src/problems.zig#palindrome

The answer is $n$ minus the longest palindromic **suffix**, found with the prefix function of
`reverse(s) + separator + s`: its last value is the length of the longest prefix of the reversed string that is
a suffix of the original.

Reading that twice is worth it. The same construction with `reverse(s)` and `s` swapped answers the
*beginning*-of-string version, and getting them the wrong way round gives a plausible number on many inputs.

## 4. The longest piece two strings share

<<< @/code/projects/contests/steps/48-practice/src/problems.zig#common

Step 47's function. Checked against trying every substring of one inside the other.

## 5. Distinct substrings

<<< @/code/projects/contests/steps/48-practice/src/problems.zig#distinct

Step 47 again. Two lines, and the reason it is here is that
[step 45 solved the same problem in $O(n^2)$](/contests/strings/03-z-function) — seeing both is the point.

## 6. The longest substring appearing $k$ times

<<< @/code/projects/contests/steps/48-practice/src/problems.zig#repeated

A substring appears $k$ times exactly when $k$ suffixes share it, and those suffixes are **adjacent** in sorted
order. So the answer is the largest minimum over any window of $k-1$ consecutive LCP entries.

Reading "largest minimum over a window" and reaching for a sort is the trap. A monotonic queue does it in one
pass — which is [the sliding-window tool from part 5](/guide/data-structures/26-prefix-sums-and-sliding-windows) arriving in stage 8's problem, and the
clearest sign that these stages are not separate subjects.

The cross-test counts every substring's occurrences by brute force, which at $n \le 40$ is $O(n^4)$ and still
runs in under a second — worth remembering when you are deciding whether a slow check is affordable.

## In the project

```text
$ zig build run -Doptimize=ReleaseFast
cdeab is a rotation of abcde          yes
borders of abacaba                    3 1
characters to add to abcd              3
longest shared by banana and ananas    5
distinct substrings of banana          15
longest appearing twice in banana      3
```

Each is checkable by hand: `abacaba` has borders `aba` and `a`; `abcd` needs `cba`; `banana` and `ananas` share
`anana`; and `ana` is the longest thing appearing twice in `banana`.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/48-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/48-practice/src/main.zig [main.zig]
:::
