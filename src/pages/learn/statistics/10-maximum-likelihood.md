---
title: "Maximum likelihood"
description: "Check your understanding of likelihood, its logarithm, the best coin and the best bell, and where the squared error comes from."
group: "Statistics"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 10-maximum-likelihood
competency: "I can find the numbers that make data most probable, and say where a loss comes from"
---

# Maximum likelihood

**Read first:** [Maximum likelihood](/ai/statistics/10-maximum-likelihood) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz With 7 heads in 10 throws, the likelihood of p = 0.7 is 0.0022. What does that mean?
- [ ] The coin has p = 0.7 with a chance of 0.22%
- [x] If p is 0.7, exactly these ten throws come up with a chance of 0.22%
- [ ] The estimate is 0.22% off
- [ ] The coin isn't fair with a chance of 99.78%

It says how probable the data is, given p. How probable p is, given the data, is the question the other way round, and for that you need Bayes' rule.
:::

::: quiz Why may you take the logarithm, and still find the same best numbers?
- [ ] It makes all numbers positive
- [ ] It doesn't change the numbers much
- [x] It grows whenever the number grows, so the highest place stays where it is
- [ ] You may not, it's an approximation

The heights change, but not which one is the highest. And adding doesn't run out of digits, as multiplying does.
:::

::: quiz What do you assume if you use the squared error?
- [ ] That there are no mistakes
- [ ] That all mistakes are equally large
- [x] That the mistakes come from a bell curve
- [ ] That the line goes through 0

The logarithm of the bell is minus the square of the distance, apart from fixed numbers.
:::

::: quiz You see one single ride, and fit a bell to it. What happens?
- [ ] You get the bell of all rides
- [x] Its middle is that ride, and it gets narrower and narrower without end
- [ ] The mean is 0
- [ ] Nothing, the formula needs a slope

The narrower the bell, the higher it is at that one point. Maximum likelihood with too little data is far too sure.
:::

## Predict

```zig
const p = bestCoin(3, 1);
const fits = coin(3, 1, p) > coin(3, 1, 0.5);
```

::: quiz What are `p` and `fits`?
- [ ] 3 and true
- [x] 0.75 and true
- [ ] 0.75 and false
- [ ] 0.5 and false

The best chance is the share of heads. No other fits better, so it also beats 0.5.
:::

## Fix it

```zig
pub fn log(bell: Bell, x: f64) f64 {
    const away = (x - bell.mean) / bell.deviation;
    return -away * away / 2;
}
```

```text
error: 'likelihood.test.no bell nearby fits better' failed:
    try std.testing.expect(other.all(&mornings) <= best.all(&mornings));
```

::: quiz Which bell wins with this function?
- [ ] The narrowest one
- [x] The widest one there is, since no number is far away in it
- [ ] The one with the mean 0
- [ ] All are equal

A wide bell is also a low one, because its area has to be 1. This part is missing: `- @log(bell.deviation * @sqrt(2.0 * std.math.pi))`. If you only look for the middle, or for a line, you may leave it out, because it doesn't change. For the width you can't.
:::

## Build it

### Exercise

Build the step: the coin, the bell with its walk uphill, and the line.

Then make a loss of your own. You stand at a road and write down how many minutes pass until the next cyclist: 0.4, 2.1, 0.9, 0.2, 3.8, 1.1, 0.6, 1.7, 0.3 and 0.9. Such waiting times often have the density $r e^{-rx}$, with a rate $r$: many are short, and a few are long.

Write down the logarithm on paper, and add it up for all ten times. Work out its slope for $r$, and set it to 0. What's the best $r$, and what does it have to do with the mean?

Tests first: no rate nearby is better than your formula. Walking uphill ends up at the same place. Then draw a million waiting times with $r = 2$, as `-@log(1 - uniform(random)) / 2`, and see whether your formula finds the 2 again.

If you'd like more: mix 100 mornings from March with 100 from July, and forget which is which. A single bell doesn't fit any more. Take two, each with its own mean and deviation, and for each number the average of both densities. Walk uphill with all four numbers at once. Does it find both months? What if both bells begin at the same place? And now and then, one of the two gets narrower and narrower around a single morning. Why does maximum likelihood like that so much, and what would you do about it?

```sh
zig build test --summary all
```
