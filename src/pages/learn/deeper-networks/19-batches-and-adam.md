---
title: "Batches and Adam"
description: "Check your understanding of small batches, momentum, and a step size for each weight."
group: "Deeper networks"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 19-batches-and-adam
competency: "I can train a network in small batches, and say what momentum and Adam do with the slopes"
---

# Batches and Adam

**Read first:** [Batches and Adam](/ai/deeper-networks/19-batches-and-adam) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz You take 100 rows in a batch instead of 25. How much closer is the slope to the true one?
- [ ] Four times as close
- [x] Twice as close
- [ ] Just as close
- [ ] 75 times as close

It goes with the square root of the number, as with every average.
:::

::: quiz 6000 rows, 60 in a batch. How many steps are in one epoch?
- [ ] 60
- [x] 100
- [ ] 6000
- [ ] It depends on the rate

An epoch is one round through all rows: 6000 / 60.
:::

::: quiz For 100 steps, the slope of a weight goes 5, −5, 5, −5 and so on. What does Adam do with it?
- [ ] Large steps, since 5 is a lot
- [x] Tiny steps, since the average is close to 0
- [ ] Always steps of exactly the rate
- [ ] It divides by 0

m is nearly 0, and √v is 5. The slopes don't agree on where to go.
:::

::: quiz You multiply the loss by 1000. What happens to the steps?
- [x] The plain ones get 1000 times as large, and Adam's stay the same
- [ ] Both get 1000 times as large
- [ ] Both stay the same
- [ ] Adam's get 1000 times smaller

Adam divides by the usual size of the slopes, and that has grown by 1000 as well.
:::

## Predict

```zig
var optimizer: Optimizer = try .init(arena, .momentum, 0.1, &.{param});
// The weight is 1, and the slope is 1 each time.
optimizer.step(&.{param});
// ...set the slope to 1 again
optimizer.step(&.{param});
```

::: quiz What's the weight after both steps?
- [ ] 0.8
- [x] 0.71
- [ ] 0.9
- [ ] 0.81

The speed is first 1 and then 0.9 × 1 + 1 = 1.9. So 1 − 0.1 − 0.19.
:::

## Fix it

Somebody thinks the two divisions are too complicated, and leaves them out:

```zig
const mean = o.means[i];
const square = o.squares[i];
return o.rate * mean / (@sqrt(square) + 1e-8);
```

```text
error: 'optimizer.test.the first two steps, worked out by hand' failed:
       actual 0.6837722589831603, not within absolute tolerance 0.000001 of expected 0.9
```

::: quiz Why is the first step more than three times too large?
- [ ] The rate is too large
- [x] v is still far too small, only 0.001 of the square. Its root is 32 times too small, while m is only 10 times too small
- [ ] m is too large
- [ ] 1e-8 is too small

Both averages start at 0, but v is much slower. 0.1 / √0.001 = 3.16. The divisions correct just that, and after a few thousand steps they hardly matter any more.
:::

## Build it

### Exercise

Build the step: the batches, and an optimizer that knows all three ways.

Then add two things that nearly every large network is trained with. First, [weight decay](/ai/learning-from-data/15-overfitting#cure-2-hold-the-weights-down): before each step, multiply every weight by $1 - \text{rate} \times 0.01$, separately from the slopes. That's called **AdamW**. Second, a rate that changes: it grows evenly for the first 50 steps, and then falls to 0 along a half [cosine wave](/maths/angles/05-waves).

Tests first: with slopes that are always 0, each weight shrinks by exactly that factor. The rate is 0 at the start, highest at step 50, and 0 again at the end. Then compare the loss after 400 steps on rows the network hasn't seen, with and without both. Is the difference larger than the one between two different seeds?

If you'd like more: abatch of 1000 rows doesn't fit into memory, but 100 do. Can you still get exactly the same step? Your slopes get added with `+=`, so nothing stops you from going through the graph ten times before you take a step. By how much do you have to divide? Test that it's the same to the last digit but a few. Then think bigger: ten computers, each with a tenth of the batch. What do they have to send to each other, and how much of it?

```sh
zig build test --summary all
```
