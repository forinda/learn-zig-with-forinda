---
title: "What the sorted suffixes share"
description: "The LCP array turns sorted order into answers: the longest repeated substring, the distinct-substring count in one pass, and a prediction that matched the measurement."
group: "Strings"
order: 5
step: 47-repeats
level: "hard"
---

# What the sorted suffixes share

A suffix array alone sorts the suffixes. The LCP array says how much each adjacent pair **shares**, and that one
extra array is what turns the sorted order into answers.

## Kasai's algorithm

<<< @/code/projects/contests/steps/47-repeats/src/repeats.zig#kasai

The trick is the order: walk the suffixes by **position**, not by rank.

When you move from suffix $i$ to suffix $i+1$ you drop one character from the front, so the shared length with
its neighbour falls by at most 1. Carrying `k` across the loop and decrementing it makes the whole thing $O(n)$,
where computing each entry from scratch would be $O(n^2)$.

That bound is the same accounting as KMP and the Z function: a quantity that falls by at most 1 per step and
rises only when work is done. Three algorithms in this stage, one argument.

```text
the suffix and LCP arrays of banana
     rank   position   suffix     shares with the next
        0          5   a          1
        1          3   ana        3
        2          1   anana      0
        3          0   banana     0
        4          4   na         2
        5          2   nana       -
  longest repeated substring: ana (3 characters, at position 3)
  distinct substrings: 15
```

## The longest repeated substring

<<< @/code/projects/contests/steps/47-repeats/src/repeats.zig#longest

Two occurrences of the same substring are two suffixes sharing that prefix, and sorted suffixes put the most
similar ones next to each other. So the answer is simply **the largest LCP entry** — a maximum over an array,
once the array exists.

```text
the longest repeated substring of 500000 random characters over two letters
  35 characters long, found in 139 ms
  it really occurs 2 times, checked by scanning
  chance says about 37
```

The prediction: there are about $n^2/2$ pairs of positions, and a pair agrees for $k$ characters with probability
$2^{-k}$, so the longest agreement is about $\log_2(n^2/2) = 37$.

Measured 35. **Measuring against a prediction is how you tell a correct answer from a plausible one** — a bug
here would give a number too large or too small to fit, and 35 against 37 is exactly the agreement you want from
a random variable with a long tail.

## Counting distinct substrings, properly

<<< @/code/projects/contests/steps/47-repeats/src/repeats.zig#distinct

Each suffix contributes its own length in prefixes, and `lcp[i]` of them were already contributed by the previous
suffix in sorted order. So the answer is the sum of lengths minus the sum of LCPs — one pass.

```text
counting distinct substrings of random text over two letters
        length         suffix array     answer
         10000                 2 ms   49883268
         50000                10 ms   1249299988
        200000                50 ms   19996798548
```

[Step 45](/contests/strings/03-z-function) did this in $O(n^2)$ and stopped being usable in the low thousands.
200,000 characters in 50 ms here, and the answer is nearly 20 billion — a number you could not reach by
enumerating.

## The longest piece two strings share

<<< @/code/projects/contests/steps/47-repeats/src/repeats.zig#common

Join with a separator, build the array, and look for the largest LCP between two adjacent suffixes **that came
from different halves**.

Two guards doing two different jobs. The separator stops a candidate spanning the join. Checking which half each
suffix came from stops the answer being a repeat inside one string — and leaving that out gives an answer that is
right whenever neither string repeats itself, which is most random input.

## In the project

Four cross-tests. The LCP array against comparing each adjacent pair directly. The longest repeated substring
against trying **every pair of positions** — and then separately checking that the reported position really holds
a substring occurring twice, because a correct length with a wrong position is a real failure mode. The distinct
count against a hash set. The common substring against trying every substring of one inside the other.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/47-repeats/src/repeats.zig [repeats.zig]
<<< @/code/projects/contests/steps/47-repeats/src/main.zig [main.zig]
:::

Stage 8 ends here. [Practice: strings](/contests/strings/practice) has six more problems, and four of them could
be solved by hashing — three of those better solved exactly.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/strings/05-repeats) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
