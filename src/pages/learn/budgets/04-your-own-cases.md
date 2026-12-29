---
title: "Your own cases"
description: "Check your understanding of stress testing: why the brute force is allowed to be slow, why the random cases must be tiny, and what a stress test does not prove."
group: "Problems and budgets"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 04-your-own-cases
competency: "I can test a solution against cases I wrote myself"
---

# Your own cases

**Read first:** [Your own cases](/contests/budgets/04-your-own-cases) in Contests. This lesson checks you understood
it.

## Recall

::: quiz Why does the stress test draw values from `-3..3` instead of `-1000..1000`?
- [ ] Small numbers are faster to compare
- [ ] To avoid overflow in the brute force
- [x] A narrow range makes ties, zeroes and all-negative cases common, and that is where the bugs are
- [ ] So the failing case fits on one line

The bug needs an all-negative case. With a wide range those are vanishingly rare, and the stress test would report
success for hours.
:::

::: quiz Why is it fine that the brute force is $O(n^2)$ and would never pass?
- [ ] It is only used on the examples from the statement
- [x] Its only job is to be obviously correct, and it only ever runs on cases of at most 8 numbers
- [ ] It is faster than the correct solution at small sizes
- [ ] It is not fine, but there is no alternative

Correctness is the only property it needs. Make it as dumb as possible.
:::

::: quiz The buggy solution passed `{1, 2, 3}`, `{-1, 5, -1}`, `{4, -1, 4}` and `{2, -5, 7, 1}`. What does that show?
- [ ] That the bug is rare and not worth fixing
- [x] That hand-written examples test the cases you already thought of, which is why they miss what you got wrong
- [ ] That the examples were chosen badly
- [ ] That the bug only appears at large `n`

You cannot write a test for a case you have not imagined. The random search does not need to imagine it.
:::

::: quiz What does a hundred thousand passing random cases prove?
- [ ] That the solution is correct
- [ ] That the solution is fast enough
- [x] Much less than it feels like: nothing about large inputs, and nothing about the time limit
- [ ] That the brute force is also correct

It is a cheap way to be wrong less often, which is not the same as being right.
:::

## Predict

::: quiz `findDisagreement` is run against the *correct* solution with 20,000 tries. What does it return, and what
would it mean if it returned a case?

- [x] `null` — and a case would mean either Kadane's is wrong or the brute force is
- [ ] A case, because random testing always eventually finds one
- [ ] `null`, which proves the fast solution is correct
- [ ] It cannot be run against the correct solution

Two independent solutions disagreeing tells you one of them is wrong, not which. That is still far more than you
knew before.
:::

## Fix it

::: quiz This stress test runs, reports no disagreement, and the bug ships. What is wrong with it?

```zig
const len = r.intRangeAtMost(usize, 1, max_len);
for (case[0..len]) |*x| x.* = r.intRangeAtMost(i64, 0, 3);
if (solve.brute(case[0..len]) != suspect(case[0..len])) return len;
```

- [ ] `max_len` is too small
- [ ] It needs more than 100,000 tries
- [x] Every value is non-negative, so the all-negative case the bug needs can never be generated
- [ ] `brute` and `suspect` are the wrong way round

The loop is fine and the count is fine. The generator cannot produce the failing case, so the test is guaranteed to
pass while the bug remains. A stress test that cannot fail is worse than no stress test, because it reports success.
:::

## Build it

```text
$ cd code/projects/contests/steps/04-your-own-cases
$ zig build test
$ zig build run
```

The tests check that both solutions agree on hand-worked answers, that the buggy one really does pass those same
examples, that it fails on an all-negative case, and that the stress test finds the disagreement across several
seeds.

### Exercise

Write a third wrong solution and let the stress test catch it. A good one to try: return the largest sum of any run
**of at least two numbers**, which is a different problem and differs from the right answer whenever the single
largest number beats every pair.

Predict the smallest case that separates them before you run it, then check whether the stress test finds that one
or something smaller.
