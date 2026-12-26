---
title: "Random samples"
description: "Check your understanding of numbers by chance, averages that settle down, the square root of n, and the bell curve."
group: "Statistics"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 08-random-samples
competency: "I can draw numbers by chance, and say how far their average is from the truth"
---

# Random samples

**Read first:** [Random samples](/ai/statistics/08-random-samples) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz An average of 50 measurements isn't exact enough. You want it three times as exact. How many do you need?
- [ ] 150
- [ ] 200
- [x] 450
- [ ] 500

The standard deviation of an average falls with the square root. For a third of it, you need nine times as many.
:::

::: quiz A fair coin has shown heads six times in a row. How likely is heads now?
- [ ] Less than a half, since tails is due
- [x] A half
- [ ] More than a half, it's on a run
- [ ] 1 in 128

The coin has no memory. The six heads don't get made up for, they only count for less and less among many throws.
:::

::: quiz What becomes a bell curve, if there's enough of it?
- [ ] The faces of a die, if you throw it often enough
- [x] The averages of many throws each
- [ ] Every list of numbers
- [ ] The seeds

The faces of a single die stay flat for ever: a sixth each. Only averages, or sums, form a bell.
:::

::: quiz You want to test a function that uses chance. What do you do?
- [ ] Run it until the test passes
- [ ] Allow any result
- [x] Give it a fixed seed, and a tolerance of a few standard deviations
- [ ] Leave it out, chance can't be tested

With a fixed seed, the test does the same each time. And the tolerance comes from what chance may do, not from what happens to pass.
:::

## Predict

```zig
const chance = 0.2;
const x = if (random.float(f64) < chance) @as(f64, 10) else 0;
```

::: quiz What's the average of `x` after very many draws?
- [ ] 0.2
- [x] 2
- [ ] 5
- [ ] 10

In 20% of all cases it's 10, otherwise 0. So the expected value is 0.2 × 10 = 2, though `x` is never 2.
:::

## Fix it

Somebody wants the averages to be the same in each run, and puts the seed into the loop:

```zig
for (out) |*one| {
    var prng: std.Random.DefaultPrng = .init(7);
    one.* = average(prng.random(), draw, count);
}
```

```text
error: 'sample.test.four times as many numbers: the averages lie half as far apart' failed:
       actual 0.926857142856908, not within absolute tolerance 0.05 of expected 2
```

::: quiz What happened?
- [ ] 7 is an unlucky seed
- [ ] The tolerance is too small
- [x] Every average is made from the same numbers, so all of them are equal
- [ ] A new generator is always wrong at first

The row begins again each time. All 20,000 averages are the same, their standard deviation is 0 but for rounding, and the test compares two rounding errors. One generator, outside the loop, and with a fixed seed each run is the same as well.
:::

## Build it

### Exercise

Build the step: `uniform`, the die, yes or no, the bell curve, and `averages`.

Then use it on a neuron. It has 100 inputs, each from the bell curve, and 100 weights by chance, also from the bell curve. What comes out is the sum of 100 products. How far do the results of 20,000 such neurons lie apart?

Tests first: the standard deviation is about 10, and with all the weights multiplied by 0.1, it's about 1. So how large should the weights of a neuron with $n$ inputs be at the start? Now put ten layers with 100 neurons one after another, and compare the weights times 0.08, 0.1 and 0.12. What does a network do whose signal gets lost on the way, or grows and grows?

If you'd like more: draw from a **heavy tail**: `1 / (1 - uniform(random))`. Most numbers are small, but now and then there's a huge one. Watch the average so far, as in `settle`, for a million draws. Does it settle down? What about the square root of the same number? Say what's different, and find out which of the two has an expected value.

```sh
zig build test --summary all
```
