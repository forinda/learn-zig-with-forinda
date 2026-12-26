---
title: "Learning"
description: "Check your understanding of the loss, derivatives, the chain rule, gradient descent, and what the rate does."
group: "A neural network"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 02-learning
competency: "I can work out and check the mathematics a network learns with"
---

# Learning

**Read first:** [Learning](/projects/neural-network/02-learning) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why are the mistakes squared before they are averaged?
- [ ] To make the loss smaller
- [x] So that mistakes above and below can't cancel out, and large ones count for more
- [ ] Because f32 has no negative numbers
- [ ] So the loss is a whole number

Averaging -3 and 3 gives 0, a perfect score for a model that is wrong twice.
:::

::: quiz The slope of the loss for `w` is -17. Which way should `w` move?
- [x] Up
- [ ] Down
- [ ] Not at all
- [ ] It depends on b

A negative slope means the loss falls as `w` grows. Descent subtracts the slope, and subtracting a negative number adds.
:::

::: quiz A loss is `m²`, and `m = w × x`. What is its slope for `w`?
- [ ] 2m
- [ ] x
- [x] 2m × x
- [ ] 2x

The chain rule: the slope of `m²` for `m` (2m) times the slope of `m` for `w` (x).
:::

::: quiz Why keep `measuredSlopes`, when `slopes` is faster?
- [ ] It is more accurate
- [x] It follows the definition, so it catches a mistake in the formula
- [ ] It uses less memory
- [ ] Training needs both

A wrong formula still runs, and learns badly. Measuring is too slow to train with, and good for a test.
:::

## Predict

The loss is `(w - 3)²`, `w` starts at 0, and the rate is 0.1:

```zig
w -= 0.1 * 2 * (w - 3);
w -= 0.1 * 2 * (w - 3);
```

::: quiz What is `w` after both steps?
- [ ] 0.6
- [x] 1.08
- [ ] 1.2
- [ ] 3

First 0.1 × 6 = 0.6. Then the slope is only 2 × (0.6 - 3) = -4.8, so it moves 0.48 more. The steps shorten by themselves.
:::

## Fix it

```zig
return total / examples.len;
```

```text
src/learn.zig:25:18: error: incompatible types: 'f32' and 'usize'
    return total / examples.len;
           ~~~~~~^~~~~~~~~~~~~~
```

::: quiz What is the fix?
- [ ] Make `total` a usize
- [x] Convert the length: `@as(f32, @floatFromInt(examples.len))`
- [ ] Use `@divTrunc`
- [ ] Remove the division

Zig never turns a whole number into a float on its own, because large ones lose digits.
:::

## Build it

### Exercise

Fit a curve: `y = a × x² + w × x + b`. Work out the slope for `a` on paper first, with the chain rule. Tests first: the
formula matches the measured slope, and five points from a curve you chose give its three numbers back. (The rate has
to be smaller. Why?)

```sh
zig build test --summary all
```
