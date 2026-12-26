---
title: "Overfitting"
description: "Check your understanding of learning the noise, bias and variance, and what helps against each."
group: "Learning from data"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 15-overfitting
competency: "I can see when a model learns the noise, tell bias from variance, and choose the right cure"
---

# Overfitting

**Read first:** [Overfitting](/ai/learning-from-data/15-overfitting) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz The loss is 0.01 on what the model learned, and 0.9 on other rows. What's going on?
- [ ] It underfits
- [x] It overfits: it has learned the chance by heart
- [ ] The rate is too small
- [ ] All is well, 0.01 is very good

The gap between the two is the sign.
:::

::: quiz The loss is 0.8 on what the model learned, and 0.82 on other rows. Chance alone would be 0.1. What helps?
- [ ] More data
- [ ] Holding the weights down
- [x] A model with more freedom
- [ ] Stopping earlier

It isn't even good on what it knows. That's bias, and data doesn't help against it.
:::

::: quiz You learn 100 times from new points. All 100 curves look nearly the same, but they're all wrong in the same way. What is it?
- [x] High bias, low variance
- [ ] Low bias, high variance
- [ ] Both high
- [ ] Both low

It's like a line through points that lie on a curve.
:::

::: quiz How do you choose λ?
- [ ] So that the loss on what it learned is smallest
- [x] So that the loss on the rows to choose with is smallest
- [ ] As large as possible
- [ ] With the last part of the data

On what it learned, λ = 0 always wins. And the last part has no say in anything.
:::

## Predict

```zig
const a = fit(&xs, &ys, 3, 0).loss(&xs, &ys);
const b = fit(&xs, &ys, 9, 0).loss(&xs, &ys);
const c = fit(&xs, &ys, 9, 10).loss(&xs, &ys);
```

::: quiz Which one is the smallest?
- [ ] `a`
- [x] `b`
- [ ] `c`
- [ ] It depends on the points

It's about the points that were learned. There, more freedom always wins, and holding down only makes it worse. On other points, it could be any of the three.
:::

## Fix it

```zig
for (0..most + 1) |i| left[i][i] += if (i <= power) @max(hold, 1e-10) else 1;
```

```text
error: 'curve.test.holding down makes the weights smaller, down to a flat line at the mean' failed:
       actual -0.00000000002410872251636369, not within absolute tolerance 0.000001 of expected -0.08336241537455077
```

::: quiz What's wrong?
- [ ] `hold` has to be taken away, not added
- [ ] `1e-10` is too small
- [x] The loop begins at 0, so the bias is held down too. It should begin at 1
- [ ] The weights that aren't used must become 0

If everything is held down hard, a flat line should remain, at the height of the points. With the bias held down as well, it's pulled to 0. Points around 1000 would come out at 0.
:::

## Build it

### Exercise

Build the step: the curves, holding down, and bias and variance.

Then let the program choose. For powers from 1 to 15 and for `hold` from `1e-9` to 1, find the best pair with cross-validation, with `turns` from the last step as a model. Tests first: for 200 sets of 20 points, your choice should on average be far better on 500 other points than always taking power 15, and at most a tenth worse than always taking power 3. Why isn't it better than that? Remember how few points it has to choose with.

And then stop early. Learn power 15 by walking downhill, starting from zeros, without holding anything down. Every 100 steps, write down both losses. Does the second one turn up? What do the weights look like at the best place, compared with the exact answer?

If you'd like more: for a long time, everybody drew the loss on others as a U: too simple on the left, too free on the right. But the largest networks have more weights than there are rows, they learn all of them by heart, and they're still good on others. Try it: 20 points, and powers up to 60. Instead of powers of x, take waves, `cos(n · acos(x))`, so that the numbers stay small. Of all curves that go through every point, take the one with the smallest weights (a tiny `hold` does that). What does the loss on others do when there are as many weights as points, and what does it do after that? It's called double descent.

```sh
zig build test --summary all
```
