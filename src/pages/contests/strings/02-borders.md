---
title: "What a failed comparison told you"
description: "KMP derived from one question: when the scan fails at position k, it has just learned the previous k characters matched. 58.84 ms against 0.763 ms on the input a contest will actually give you."
group: "Strings"
order: 2
step: 44-borders
level: "standard"
---

# What a failed comparison told you

The question behind KMP is not "how do I match faster". It is **what did the failed comparison tell me?**

When the obvious scan fails at position $k$ of the pattern, it has just learned that the previous $k$ characters
of the text match the pattern's first $k$ characters. Restarting one character along throws that away.

## The prefix function

<<< @/code/projects/contests/steps/44-borders/src/borders.zig#border

```text
the prefix function of ababcababa
  a b a b c a b a b a
  0 0 1 2 0 1 2 3 4 3
```

At index 8 the answer is 4: `abab` is both a prefix and a suffix of `ababcabab`. At index 9 it drops to 3,
because the final `a` leaves only `aba` matching.

**"Proper" is what makes this non-trivial.** Without it the answer would always be the whole length.

The loop looks quadratic and is not. `k` rises by at most 1 per character, so it can fall by at most $n$ in
total across the whole run — the inner `while` is amortised $O(1)$, the same accounting as a stack whose pushes
bound its pops.

## Matching

<<< @/code/projects/contests/steps/44-borders/src/borders.zig#match

The same loop, run against the text instead of the pattern. On a mismatch it consults `border` to find how much
of the match it can keep, so **the text pointer never goes backwards**.

```text
matching a*b in a string of a, which is the scan's worst case
          text     pattern         scan          KMP
          2000        1000       0.01 ms     0.011 ms   both found 0
          8000        4000       0.22 ms     0.049 ms   both found 0
         32000       16000       2.69 ms     0.184 ms   both found 0
        128000       64000      58.84 ms     0.763 ms   both found 0
```

Each row quadruples the length, so a quadratic scan should cost about $16\times$ more — it costs $12\times$ then
$22\times$, bracketing it, the difference being cache behaviour and vectorised compare.

Note the first row: at $n = 2{,}000$ they are the same speed, and KMP is fractionally slower. The quadratic
algorithm is not slow at every size, which is why "use KMP" is advice and "the scan is $O(nm)$ and here is $n$
and $m$" is reasoning.

And this is a case a contest will actually give you. A pattern that nearly matches everywhere is one line of
input to write.

## The thing the prefix function also answers

<<< @/code/projects/contests/steps/44-borders/src/borders.zig#period

```text
the shortest string whose repetition gives the whole
                  string     border   period   repeats a shorter piece
                  ababab          4        2   yes
                    aaaa          3        1   yes
                   abcde          0        5   no
                   ababa          3        2   no
               abcabcabc          6        3   yes
                abcabcab          5        3   no
```

$n - \text{border}[n-1]$ is the period, and the string is a repetition exactly when that **divides** $n$.

Look at `ababa`: its period is 2 and 5 is not divisible by 2, so it is *not* `ab` repeated. The divisibility
check is not a detail to remember — it is the answer. `abcabcab` is the same shape: period 3, length 8, so it is
a prefix of a repetition rather than a repetition.

This is why the prefix function is worth building even when you are not matching anything.

## In the project

The cross-test checks the prefix function against its **definition** — for each index, trying every proper
length from longest down — rather than against a second implementation. Two letters, so there is plenty of
structure for it to get wrong.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/44-borders/src/borders.zig [borders.zig]
<<< @/code/projects/contests/steps/44-borders/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/strings/02-borders) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
