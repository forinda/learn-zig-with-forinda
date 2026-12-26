---
title: "Probability"
description: "Check your understanding of softmax, exponentials and logarithms, cross-entropy, and what a guess costs."
group: "A neural network"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 05-probability
competency: "I can work out and check the mathematics a network learns with"
---

# Probability

**Read first:** [Probability](/projects/neural-network/05-probability) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does softmax use `e^z`, and not the scores themselves?
- [ ] It is faster
- [x] It turns any score into a number above 0, and keeps their order
- [ ] It makes them whole numbers
- [ ] Scores are always negative

A score of -1 can't be a probability. `e^-1`, divided by the total, can.
:::

::: quiz Why does `softmax` take away the largest score first?
- [ ] To round the results
- [x] `e^100` is too large for an f32, and taking the same number from every score changes nothing else
- [ ] To sort them
- [ ] So the smallest becomes 0

It cancels in the division. Without it, one large score turns every probability into nan.
:::

::: quiz Why does the loss use a logarithm?
- [ ] It is easy to compute
- [x] Multiplying many probabilities reaches 0 in an f32; their logarithms are added instead
- [ ] It hides large mistakes
- [ ] Probabilities must be negative

ln(x × y) = ln(x) + ln(y). It also punishes being sure and wrong.
:::

::: quiz A network chooses between 10 answers, and after an hour of training its loss is still 2.30. What does that tell you?
- [ ] It is nearly perfect
- [x] It's guessing: ln(10) is 2.30
- [ ] It's overfitting
- [ ] The rate is too small to matter

Learn to recognise ln(n). A loss that stays there means nothing is being learned.
:::

## Predict

```zig
var p = [_]f32{ 5, 5, 5 };
softmax(&p);
```

::: quiz What is in `p`?
- [ ] 1, 1, 1
- [ ] 5, 5, 5
- [x] 0.333, 0.333, 0.333
- [ ] 0, 0, 1

Only the differences between scores count, and there are none.
:::

## Fix it

```zig
const p = scores;
probability.softmax(&p);
```

```text
src/main.zig:16:25: error: expected type '[]f32', found '*const [3]f32'
    probability.softmax(&p);
                        ^~
src/main.zig:16:25: note: cast discards const qualifier
```

::: quiz Why is this refused?
- [ ] `p` has the wrong length
- [ ] `softmax` needs an allocator
- [x] `softmax` changes its numbers in place, and `p` is const: make it `var`
- [ ] `scores` was not copied

A `[]f32` can be written through, and a constant can't be. If a function only read them, it would take `[]const f32`.
:::

## Build it

### Exercise

Give `softmax` a **temperature**: divide every score by it first. Tests first: 1 changes nothing, a very small one
gives almost all the probability to the largest score, a very large one makes them nearly equal. What should 0 do?

```sh
zig build test --summary all
```
