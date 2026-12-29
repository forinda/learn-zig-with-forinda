---
title: "Every suffix, sorted"
description: "Check your understanding of why doubling works, what the rank pair represents, and when building a suffix array is the wrong call."
group: "Strings"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 46-suffix-arrays
competency: "I can sort the suffixes of a string and use the result"
---

# Every suffix, sorted

**Read first:** [Every suffix, sorted](/contests/strings/04-suffix-arrays) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why can two suffixes be compared by their first $2k$ characters using only the previous round's ranks?
- [ ] Because the ranks are sorted
- [x] Because that comparison is the pair (rank by the first $k$, rank of the position $k$ further along) — and
  both were computed last round
- [ ] Because $2k$ doubles each time
- [ ] Because the suffixes are distinct

Which is the whole algorithm: $\log n$ sorts of pairs of small numbers.
:::

::: quiz A plain comparison sort of the suffixes took 13,073 ms where the doubling took 15.92 ms. What input?
- [ ] Random text
- [x] A string of one repeated letter — every comparison scans to the end, which is the comparison sort's worst
  case
- [ ] English text
- [ ] A palindrome

Both produced the same array, which the program checks rather than assumes.
:::

::: quiz The array took 44 ms to build and each query is ~300× faster than a scan. When is building it wrong?
- [ ] Never
- [x] Below about a hundred queries against one text — under that, step 44's KMP is linear per pattern and needs
  no array
- [ ] When the text is large
- [ ] When the pattern is short

A count of queries, not a rule of thumb.
:::

::: quiz Why does the project's cross-test use an alphabet of two letters?
- [ ] To keep the strings short
- [x] Because many ties give the doubling real work to do — with 26 letters the first round nearly finishes the
  job and leaves the interesting code untested
- [ ] Because two letters is faster
- [ ] To match the examples

Choosing the alphabet is choosing what the test exercises.
:::

## Predict

::: quiz What is the suffix array of `aaaa`?

- [x] `3 2 1 0` — `a` < `aa` < `aaa` < `aaaa`, so the shortest suffix, at the last position, sorts first
- [ ] `0 1 2 3`
- [ ] `0 3 2 1`
- [ ] Any order, since the suffixes are equal

A prefix of a string sorts before it, which is the case the `-1` rank for a run-off end exists to handle.
:::

## Fix it

::: quiz This binary search is wrong for one class of pattern. Which?

```zig
const suffix = s[sa[mid]..];
const take = @min(suffix.len, pattern.len);
const before = switch (std.mem.order(u8, suffix[0..take], pattern)) {
    .lt => true,
    .gt => false,
    .eq => after,
};
```

- [ ] Patterns longer than the text
- [x] Patterns that a short suffix matches as far as it goes — such a suffix sorts **before** the pattern, and
  this treats it as equal, so the count is off by one
- [ ] Empty patterns
- [ ] Patterns of one character

It only shows up when the pattern reaches the end of the text, which random tests of short patterns against long
text would rarely produce. The project's test uses texts as short as one character for exactly that reason.
:::

## Build it

```text
$ cd code/projects/contests/steps/46-suffix-arrays
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

A thousand random two-letter strings are checked against sorting the suffixes outright, and occurrence counts
against the obvious scan.

### Exercise

Replace the `std.mem.sort` in each round with a counting sort over the ranks, which takes the whole build from
$O(n \log^2 n)$ to $O(n \log n)$. Measure both at $n = 10^6$ and report the ratio. Then say whether the extra code
earned its place — the honest answer depends on the limit, and you now have the number to decide with.

Then find the break-even query count for your machine rather than taking this page's hundred: build the array,
time one binary search and one scan, and divide. Report your three numbers, not just the quotient.
