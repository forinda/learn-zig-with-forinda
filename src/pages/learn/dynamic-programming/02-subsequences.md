---
title: "Subsequences"
description: "Check your understanding of why the state must be 'ending at i', what the tails array really holds, and why recovering the picks needs more than the fast algorithm keeps."
group: "Dynamic programming"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 32-subsequences
competency: "I can turn a problem into a recurrence and then into a loop"
---

# Subsequences

**Read first:** [Subsequences](/contests/dynamic-programming/02-subsequences) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why must the state be "the longest subsequence **ending at** `i`" rather than "within the first `i`"?
- [ ] Because it is smaller
- [x] Because to extend a subsequence you must know what its last element was, and "within the first `i`" does
  not say
- [ ] Because the answer is at the last index
- [ ] Because it makes the loop shorter

Choosing the state is the design decision. The recurrence then follows in one line.
:::

::: quiz What does `tails[k]` hold?
- [ ] The subsequence of length `k + 1`
- [x] The smallest value any increasing subsequence of length `k + 1` can end with
- [ ] The number of subsequences of length `k + 1`
- [ ] The index where length `k + 1` was first reached

Which is why it is sorted, and why a binary search can place each new value.
:::

::: quiz Is `tails` a table of the recurrence's answers?
- [ ] Yes, in a different order
- [ ] Yes, but only its prefix
- [x] No — its entries come from different places in the list and need not even form a subsequence; only its
  length means anything
- [ ] No, it holds indices rather than values

On `3 1 4 1 5 9 2 6` it ends as `1 2 5 6`, where the 2 comes after the 5 in the list.
:::

::: quiz The ratio between the two went 16×, 76×, 437×, 1762× as $n$ quadrupled. Why does it quadruple each
time?
- [ ] Because the answer grows
- [x] Because four times the input is sixteen times the quadratic work and about four times the other, and
  $16/4 = 4$
- [ ] Because of cache effects
- [ ] Because the binary search gets cheaper

The ratio of the two costs grows like $n / \log n$, which quadrupling $n$ roughly quadruples.
:::

## Predict

::: quiz The list is `2 2 2`. What does each version answer?

- [x] 1 from both — equal values are not increasing
- [ ] 3 from both
- [ ] 1 from the recurrence, 3 from the fast version
- [ ] 3 from the recurrence, 1 from the fast version

In the fast version it is `lowerBound` that enforces it. With `upperBound` the answer would be 3, which solves
the *non-decreasing* problem instead — and the step tests this case for exactly that reason.
:::

## Fix it

::: quiz This returns the right length and the wrong subsequence. What is missing?

```zig
var len: usize = 0;
for (a, 0..) |x, i| {
    const at = lowerBound(tails[0..len], x);
    tails[at] = x;
    at_length[at] = i;
    if (at == len) len += 1;
}
// then read at_length[0..len] as the answer
```

- [ ] `at_length` should hold values, not indices
- [x] `at_length` records only the most recent index at each length, and those indices come from different
  candidate subsequences — the walk needs a `came` link recorded per element
- [ ] The loop should run backwards
- [ ] `tails` should not be overwritten

The length is right because `len` is right. The indices are each individually real and do not belong to one
subsequence — which a test comparing only lengths would never catch.
:::

## Build it

```text
$ cd code/projects/contests/steps/32-subsequences
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Two exhaustive tests of 2,000 cases: the fast version against the recurrence on lists with many ties, and the
recovered indices checked to be in order and increasing rather than merely the right length.

### Exercise

Solve the non-decreasing version by changing one function call, and write the test that tells the two apart —
`2 2 2` is the shortest such test, and you should be able to say which call you changed and why.

Then measure the claim about ties. Generate lists from ranges of 2, 10, 100 and 1,000,000 distinct values and
compare the answers on each. Predict first which range is most likely to expose a `lowerBound`/`upperBound`
mistake, and then check whether the measurement agrees.
