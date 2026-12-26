---
title: "Logistic regression"
description: "Check your understanding of the sigmoid, the border, the slope of the loss, and a model that's sure and wrong."
group: "Learning from data"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 13-logistic-regression
competency: "I can teach a neuron to answer yes or no, and say what its border and its loss mean"
---

# Logistic regression

**Read first:** [Logistic regression](/ai/learning-from-data/13-logistic-regression) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz The sum of the neuron is 0. What does the model say?
- [ ] No
- [ ] Yes
- [x] 50%
- [ ] It can't say anything

The sigmoid of 0 is a half. This is exactly where the border is.
:::

::: quiz You double all weights and the bias. What happens to the border?
- [ ] It moves away from 0
- [ ] It turns
- [x] It stays where it is, but the model is surer on both sides
- [ ] It becomes a curve

Where the sum was 0, it's still 0. Everywhere else it's twice as large.
:::

::: quiz The share of right answers stays the same, but the loss is falling. What's going on?
- [ ] There's a mistake in the loss
- [ ] The rate is too large
- [x] The answers are the same, but the model gets surer where it's right, or less sure where it's wrong
- [ ] It's learning the answers by heart

The share only counts sides. The loss takes into account how sure the model was.
:::

::: quiz Why doesn't one use the squared mistake after a sigmoid?
- [ ] It can be negative
- [x] When the model is sure and wrong, its slope is nearly 0, and it hardly learns
- [ ] It's too steep
- [ ] It only works with two inputs

The sigmoid is flat at both ends, and its slope gets multiplied in. The logarithm cancels just that.
:::

## Predict

```zig
const model: Model(2) = .{ .weights = .{ 1, -1 }, .bias = 0 };
const a = model.chance(.{ 3, 3 });
const b = model.chance(.{ 1000, 0 });
```

::: quiz What are `a` and `b`, rounded?
- [ ] 1 and 1
- [x] 0.5 and 1
- [ ] 0.5 and 1000
- [ ] 0 and `nan`

3 − 3 is 0, so 0.5. And e to the power of −1000 is 0 in an f64, so b is 1 / 1.
:::

## Fix it

```zig
const off = model.score(x) - @as(f64, if (yes) 1 else 0);
```

```text
error: 'logistic.test.the slopes agree with measured ones' failed:
       actual 0.012877625465016905, not within absolute tolerance 0.00000001 of expected -0.0002726915526718443
```

::: quiz What's wrong?
- [ ] The truth has to be 1 or -1
- [ ] The step for measuring is too large
- [x] It compares the sum with the truth, not the probability: `model.chance(x)`
- [ ] The slope for the bias is missing

This way it's linear regression through zeros and ones. It would even learn something, and the share of right answers would look fine. Only the comparison with measured slopes shows it.
:::

## Build it

### Exercise

Build the step: the sigmoid, the cost, the slopes and the walk.

Then turn it on the 60 mails from [Bayes' rule](/ai/statistics/09-bayes-rule). Each word that you've seen in the 40 mails to learn from becomes an input: 1 if it's in the mail, and 0 if not. So there are over a hundred weights, and only 40 mails.

Tests first: before the first step, the loss is `@log(2)`. After 500 steps with rate 0.5, all 40 mails are right. How many of the 20 others? Look at the ten largest and the ten smallest weights, and compare them with those that were counted. Then let it run for 50,000 steps. What do the weights do? All 40 have been right for a long time, so why don't they ever stop growing?

If you'd like more: astraight border isn't always enough. Put 100 riders in a ring around 50 others, and try to separate them. It doesn't work, however long you walk. Now give the model three inputs instead of two: $x$, $y$, and $x^2 + y^2$. Draw the border again. It's a circle! The model still only draws something straight. Where is it straight, then? And what would a network do if nobody told it about $x^2 + y^2$?

```sh
zig build test --summary all
```
