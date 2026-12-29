---
title: "What a failed comparison told you"
description: "Check your understanding of why the prefix function's inner loop is amortised constant, what 'proper' is doing, and why a period must divide the length."
group: "Strings"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 44-borders
competency: "I can match a pattern in linear time"
---

# What a failed comparison told you

**Read first:** [What a failed comparison told you](/contests/strings/02-borders) in Contests. This lesson checks
you understood it.

## Recall

::: quiz What does a failed comparison at position $k$ of the pattern tell you?
- [ ] That the pattern does not occur here
- [x] That the previous $k$ characters of the text match the pattern's first $k$ — information the obvious scan
  throws away by restarting one character along
- [ ] That $k$ characters can be skipped
- [ ] Nothing useful

The prefix function is what you need to keep it.
:::

::: quiz Why is the prefix function's inner `while` loop amortised $O(1)$?
- [ ] Because it rarely runs
- [x] Because `k` rises by at most 1 per character, so across the whole run it can fall by at most $n$ — the same
  accounting as a stack whose pushes bound its pops
- [ ] Because the pattern is short
- [ ] Because of the border array

Which is why the whole thing is linear despite looking nested.
:::

::: quiz `ababa` has border 3 and period 2, and is **not** `ab` repeated. Why?
- [x] Because 5 is not divisible by 2 — the string is a prefix of a repetition, not a repetition
- [ ] Because its border is odd
- [ ] Because the period must be 1
- [ ] Because `ababa` is a palindrome

The divisibility check is not a detail to remember, it is the answer.
:::

::: quiz At $n = 2{,}000$ the quadratic scan and KMP took the same time. What follows?
- [ ] The measurement is wrong
- [x] That the quadratic algorithm is not slow at every size — "use KMP" is advice, while "the scan is $O(nm)$,
  and here are $n$ and $m$" is reasoning
- [ ] That KMP is only for large inputs
- [ ] That the scan is actually linear

At $n = 128{,}000$ the same comparison is 58.84 ms against 0.763 ms.
:::

## Predict

::: quiz What does `findAll("aaaa", "aa")` return, and why does the count matter?

- [x] Three positions — 0, 1 and 2 — because after a match the code sets `k = border[k-1]` rather than 0, so
  overlapping matches are found
- [ ] Two positions, 0 and 2
- [ ] One position, 0
- [ ] Four positions

Resetting `k` to 0 after a match is the common bug, and it only shows up on overlapping input.
:::

## Fix it

::: quiz This prefix function is subtly wrong. What input breaks it?

```zig
border[0] = 0;
var k: usize = 0;
for (1..pattern.len) |i| {
    if (pattern[i] != pattern[k] and k > 0) k = border[k - 1];
    if (pattern[i] == pattern[k]) k += 1;
    border[i] = k;
}
```

- [ ] An empty pattern
- [x] One where the fallback has to happen more than once — `if` instead of `while` falls back a single level,
  so `aabaaab` gets a wrong value where two fallbacks are needed
- [ ] A pattern of all one letter
- [ ] A pattern with no borders

The `while` is what makes the chain of borders a chain. With `if` it is correct on most inputs, including `aaaa`
and `abcde`, which is why the project's test compares against the definition for 800 random two-letter strings
rather than a handful of examples.
:::

## Build it

```text
$ cd code/projects/contests/steps/44-borders
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The prefix function is checked against its definition — every proper length, longest first — for 800 random
strings over two letters.

### Exercise

Count the inner loop's iterations across a whole run and confirm the amortised bound holds: the total should be
under $n$, not under $n$ per character. Find the input that comes closest to the bound, and explain what shape it
has before you search for it.

Then use the period to solve this: given a string, find the shortest string that can be repeated some whole
number of times to give it — or report that only the whole string works. You already have the function; write
the test that distinguishes `ababa` from `ababab` first, since that single pair is what separates a correct
answer from a plausible one.
