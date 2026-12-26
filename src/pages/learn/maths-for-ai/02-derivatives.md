---
title: "Derivatives"
description: "Check your understanding of the slope at a point, limits, the rules for sums, products, e and ln, the chain rule, and measuring slopes."
group: "Maths for AI"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 02-derivatives
competency: "I can work out how steep a function is with the rules, the chain rule included, and check it by measuring"
---

# Derivatives

**Read first:** [Derivatives](/ai/maths-for-ai/02-derivatives) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz At some place, a function has the slope -4. What does that tell you?
- [ ] The function is below 0 there
- [x] A small step to the right brings it down by about 4 times that step
- [ ] The function has its lowest point there
- [ ] The function has no answer there

The slope says how fast it changes, not how high it is. At a lowest point the slope of a smooth curve would be 0.
:::

::: quiz Why can't you just put in h = 0?
- [ ] The computer would round it
- [ ] The slope would always be 0
- [x] It would be 0 divided by 0, and that has no answer
- [ ] The two points would be too far apart

So first do the division with letters: (2xh + h²) / h = 2x + h. After that, h may shrink to nothing.
:::

::: quiz u has the slope 2 for x, and y has the slope -5 for u. What slope has y for x?
- [x] -10
- [ ] -3
- [ ] 7
- [ ] -2.5

In a chain, slopes are multiplied. x goes a little to the right, u twice as far, and y goes 5 times as far as that in the other direction.
:::

::: quiz You measure a slope in an `f64` with h = 1e-15, and it's far off. Why?
- [ ] h is too large
- [ ] The function isn't smooth
- [ ] An `f64` can't hold 1e-15
- [x] The two results differ only in their last digits, and those are nearly all rounding

`1e-5` with a point on each side is a good choice. An `f64` can hold 1e-15 easily, but not 1 + 1e-15 with many correct digits after it.
:::

## Predict

```zig
const x: Value = .variable(3);
const y = x.times(x).plus(x).plus(.constant(10));
```

::: quiz What are `y.y` and `y.slope`?
- [ ] 22 and 17
- [x] 22 and 7
- [ ] 22 and 6
- [ ] 12 and 7

9 + 3 + 10 = 22. The slope of x² is 2x, so 6 here, x adds 1, and a constant adds nothing.
:::

## Fix it

Someone wrote `times` from memory:

```zig
pub fn times(a: Value, b: Value) Value {
    return .{ .y = a.y * b.y, .slope = a.slope * b.slope };
}
```

```text
error: 'derivative.test.every rule agrees with the slope on paper, and with the measured one' failed:
       actual 1, not within relative tolerance 0.000000000001 of expected 0.5
```

::: quiz The first example is x² at x = 0.25. What belongs there?
- [ ] `.slope = a.slope + b.slope`
- [ ] `.slope = a.y * b.y * a.slope * b.slope`
- [x] `.slope = a.slope * b.y + a.y * b.slope`
- [ ] `.slope = 2 * a.y`

One grows while the other holds still, and the other way round: 1 × 0.25 + 0.25 × 1 = 0.5. The last answer is right for x × x, but not for x² × eˣ.
:::

## Build it

### Exercise

Build the step: `measured`, and `Value` with its rules. Then teach `Value` the function from the last lesson's exercise:

$$
\text{sigmoid}(u) = \frac{1}{1 + e^{-u}}
$$

There's something nice about its slope: you can work it out from the result alone. If $s$ is what comes out, the slope is $s \times (1 - s)$. Don't believe it, measure it. Where is it steepest, and how steep is it there?

Tests first: the slope of `sigmoid` agrees with the measured one for many u from -10 to 10. The chain rule is in it: `sigmoid(3x)` is three times as steep at 0 as `sigmoid(x)`. And at u = 50 the slope is almost 0. What does that mean for a chain that goes through it?

```sh
zig build test --summary all
```

## Stretch

Write the way back from `sigmoid`: a function that gets y and gives x. You can find it like our `ln`, by halving. But there's also a formula, and you can work it out: start at $y = 1 / (1 + e^{-x})$, and turn it round step by step until x stands alone. Test that both ways agree. Then give it a slope, too. The page says how the slope of a mirror image comes about, with `ln`. Does it work here as well?
