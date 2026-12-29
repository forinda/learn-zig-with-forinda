---
title: "What the sorted suffixes share"
description: "Check your understanding of why Kasai walks by position, why the distinct count subtracts the LCPs, and what the two guards in the common-substring search each prevent."
group: "Strings"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 47-repeats
competency: "I can sort the suffixes of a string and use the result"
---

# What the sorted suffixes share

**Read first:** [What the sorted suffixes share](/contests/strings/05-repeats) in Contests. This lesson checks
you understood it.

## Recall

::: quiz Why does Kasai's algorithm walk the suffixes by position rather than by rank?
- [ ] Because positions are easier to index
- [x] Because moving from suffix $i$ to $i+1$ drops one character from the front, so the shared length falls by
  at most 1 — carrying `k` across the loop is what makes it linear
- [ ] Because the ranks are not yet known
- [ ] To avoid sorting twice

Walking by rank gives no such relationship between consecutive steps.
:::

::: quiz Why is the longest repeated substring just the largest LCP entry?
- [ ] Because the LCP array is sorted
- [x] Because two occurrences of the same text are two suffixes sharing that prefix, and sorting puts the most
  similar suffixes adjacent
- [ ] Because the suffix array contains every substring
- [ ] It is a coincidence of this implementation

A maximum over an array, once the array exists.
:::

::: quiz The predicted longest repeat was 37 and the measurement was 35. What does the agreement buy you?
- [ ] Nothing; only the measurement matters
- [x] Confidence the answer is correct rather than merely plausible — a bug would give a number too large or too
  small to fit the prediction
- [ ] Proof the algorithm is correct
- [ ] That the prediction is wrong by 2

$\log_2(n^2/2)$ for $n = 500{,}000$, from about $n^2/2$ pairs each agreeing for $k$ characters with probability
$2^{-k}$.
:::

::: quiz The common-substring search has two guards: a separator, and a check that adjacent suffixes come from
different halves. What does each prevent?
- [ ] Both prevent spanning the join
- [x] The separator stops a candidate spanning the join; the half check stops the answer being a repeat inside
  one string
- [ ] The separator stops repeats; the half check stops spanning
- [ ] Both are belt-and-braces for the same case

Leaving the half check out gives an answer that is right whenever neither string repeats itself — which is most
random input, and none of the inputs worth worrying about.
:::

## Predict

::: quiz `banana` has 15 distinct substrings. How does the formula get there?

- [x] The suffix lengths sum to $6+5+4+3+2+1 = 21$, and the LCP entries `1 3 0 0 2` sum to 6 — so $21 - 6 = 15$
- [ ] $6 \times 5 / 2 = 15$ by coincidence
- [ ] By counting them individually
- [ ] $21 - 6$ where 6 is the length

Each suffix contributes its length in prefixes, less the ones its predecessor in sorted order already contributed.
:::

## Fix it

::: quiz This Kasai loop drops the decrement. What happens?

```zig
var k: u32 = 0;
for (0..n) |i| {
    if (rank_of[i] == n - 1) { k = 0; continue; }
    const j = sa[rank_of[i] + 1];
    while (i + k < n and j + k < n and s[i + k] == s[j + k]) k += 1;
    lcp[rank_of[i]] = k;
}
```

- [ ] It becomes $O(n^2)$
- [x] It gives wrong answers — `k` only ever rises, so every entry after the first large one is at least that
  large, which is not what the array means
- [ ] It crashes
- [ ] Nothing changes

The `if (k > 0) k -= 1` is not an optimisation, it is the invariant: moving one position forward can lose at most
one character of agreement, and the line is what spends that one character. Dropping it looks like removing a
micro-optimisation and silently changes the output.
:::

## Build it

```text
$ cd code/projects/contests/steps/47-repeats
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Four cross-tests, including one that checks the reported *position* of the longest repeat really holds a
substring occurring twice — a correct length with a wrong position is a real failure mode.

### Exercise

Use the LCP array to count, for each length $k$, how many distinct substrings of exactly that length the string
has. Check the total against `distinctSubstrings` and the $k = 1$ entry against the number of distinct characters.

Then answer "how many substrings occur at least twice" without enumerating them, and verify it on strings short
enough to enumerate. The answer is not the number of LCP entries above zero, and working out why is the exercise.

## Stretch

Build the LCP array for a string with a repeated block of 100,000 characters and confirm Kasai stays linear by
counting its comparisons. The comparison total should be about $2n$ regardless of the repetition, and if your
count rises with the block size you have the decrement wrong.

Then extend `longestCommon` to $m$ strings rather than two: join them all with distinct separators, and find the
shortest window of the suffix array containing at least one suffix from every string, maximising the minimum LCP
inside it. State the complexity before you write it, and say which stage's data structure the window needs.
