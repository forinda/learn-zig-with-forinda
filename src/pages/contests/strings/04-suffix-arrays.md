---
title: "Every suffix, sorted"
description: "Sorting by the first 1 character, then 2, then 4: 13,073 ms against 15.92 ms. And the break-even point for building the array at all, measured as a count of queries."
group: "Strings"
order: 4
step: 46-suffix-arrays
level: "standard"
---

# Every suffix, sorted

Sorting $n$ suffixes with a plain comparison sort is $O(n^2 \log n)$, because each comparison can scan the whole
string. The whole technique is one idea for avoiding that.

Sort by the first 1 character. Then use those ranks to sort by the first 2, then 4, then 8. Each doubling is one
sort of **pairs of small numbers**, and there are $\log n$ of them.

## The doubling

<<< @/code/projects/contests/steps/46-suffix-arrays/src/suffix.zig#doubling

Two suffixes compared by their first $2k$ characters are compared by the pair (rank of the first $k$, rank of the
next $k$) — and both of those are already known from the previous round. That is the whole algorithm.

A sentinel smaller than every character would normally be appended; instead a suffix running off the end is given
rank $-1$ for its second half, which has the same effect without changing the string.

```text
the suffix array of banana
     rank   position   suffix
        0          5   a
        1          3   ana
        2          1   anana
        3          0   banana
        4          4   na
        5          2   nana
```

Sorted, so every suffix starting with the same text sits together. That is what turns substring search into
**prefix search**.

## What the doubling is worth

```text
building the suffix array of a string of one repeated letter
        length        sort outright      doubling
          2000                 3.36 ms       0.18 ms   same: yes
          8000                57.62 ms       0.79 ms   same: yes
         32000               851.15 ms       3.44 ms   same: yes
        128000             13073.82 ms      15.92 ms   same: yes
```

13 seconds against 16 milliseconds — $821\times$ — and both produce the same array.

All one letter is the worst case for the plain sort, where every comparison scans to the end. The doubling
compares pairs of ranks, two small numbers, and does $\log n$ sorts of them, which is where the $O(n \log^2 n)$
comes from.

## What it is for

<<< @/code/projects/contests/steps/46-suffix-arrays/src/suffix.zig#search

A pattern occurs in the text exactly when some suffix starts with it, and the suffixes are sorted, so the ones
starting with the pattern form a **contiguous block**. Two binary searches give its bounds, and the count falls
out. $O(m \log n)$ with no preprocessing of the pattern at all.

```text
a suffix array of 200000 characters over four letters: 44 ms
     pattern        occurrences   binary search   full scan
          abcd                806        0.0015 ms    0.406 ms
          aaaa                742        0.0004 ms    0.409 ms
     abcabcabc                  0        0.0006 ms    0.406 ms
    dddddddddd                  0        0.0007 ms    0.406 ms
```

Each query is about $300\times$ faster than the scan, and the array took 44 ms to build — so **it pays for itself
after roughly a hundred queries** against one text.

Below that, [step 44's KMP](/contests/strings/02-borders) is linear per pattern and needs no array at all. That is
the trade, and it is a count of queries rather than a rule of thumb. A problem with one pattern and one text does
not want a suffix array; a problem with ten thousand queries does.

## In the project

The cross-test sorts the suffixes outright and compares — 1,000 random strings over **two letters**, so there are
many ties and the doubling has real work to do. An alphabet of 26 would let the first round nearly finish the job
and leave the interesting code untested.

The search's `lowerBound` has one case worth reading: a suffix shorter than the pattern but matching as far as it
goes sorts **before** it. Getting that wrong gives off-by-one counts only when the pattern reaches the end of the
text, which random tests of short patterns would rarely produce.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/46-suffix-arrays/src/suffix.zig [suffix.zig]
<<< @/code/projects/contests/steps/46-suffix-arrays/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/strings/04-suffix-arrays) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
