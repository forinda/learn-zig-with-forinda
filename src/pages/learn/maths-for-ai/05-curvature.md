---
title: "Curvature"
description: "Check your understanding of the slope of the slope, the parabola that fits, series, the largest rate, and Newton's method."
group: "Maths for AI"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 05-curvature
competency: "I can tell from how a curve bends how large a step downhill may be"
---

# Curvature

**Read first:** [Curvature](/ai/maths-for-ai/05-curvature) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz The slope at a place is 0, and the bend is -3. Where are you?
- [ ] At the bottom of a bowl
- [x] At the top of a hill
- [ ] Nowhere special
- [ ] On a straight line

The curve bends downwards on both sides. So Newton's method would be happy here, though it's the highest point.
:::

::: quiz You go half as far from the place where the line touches. How wrong is the line now?
- [ ] Half as much
- [x] About a quarter as much
- [ ] About an eighth as much
- [ ] Just as much

What the line leaves out is mostly the part with h², and half of h squared is a quarter. An eighth is right for the parabola.
:::

::: quiz A bowl has the bend 5. From which rate on do the steps fly away?
- [ ] 0.2
- [x] 0.4
- [ ] 2.5
- [ ] 5

2 divided by the bend. At 0.2, which is 1 divided by the bend, you're there in a single step.
:::

::: quiz Why doesn't a large network learn with Newton's method?
- [ ] It isn't exact enough
- [ ] It needs a rate that nobody knows
- [ ] Networks have no bends
- [x] With a million weights there would be a million times a million bends

One for each pair of weights. There are methods that estimate a small part of them, and Adam gets by with one number for each weight.
:::

## Predict

```zig
const x: Value = .variable(3);
const y = x.times(x).plus(x.times(.constant(5)));
```

::: quiz What are `y.y`, `y.slope` and `y.bend`?
- [ ] 24, 11 and 0
- [x] 24, 11 and 2
- [ ] 24, 6 and 2
- [ ] 24, 11 and 7

x² + 5x at 3 is 9 + 15. The slope is 2x + 5 = 11, and the slope of that is 2.
:::

## Fix it

```zig
pub fn parabola(here: Value, h: f64) f64 {
    return here.y + here.slope * h + here.bend * h * h;
}
```

```text
error: 'taylor.test.half as far: the line is off by a quarter, the parabola by an eighth' failed:
       actual 3.9932970893594426, not within absolute tolerance 0.05 of expected 8
```

::: quiz What's missing?
- [ ] The third derivative
- [x] The half: h² alone already has the bend 2, so it has to be `here.bend * h * h / 2`
- [ ] A minus sign in front of the bend
- [ ] The tolerance is too small

The parabola touches the curve, but bends twice as much. So it's no better than the line: half as far, a quarter as wrong. The test with halved distances finds such mistakes, even if all values look nearly right.
:::

## Build it

### Exercise

Build the step: `Value` with its bend, the parabola, the series and Newton's step. Then find square roots with it.

The square root of $s$ is the number whose square is $s$. So you're looking for the place where $x^2 - s$ is 0. That's not a lowest point but a zero, and Newton's method can do that as well, one derivative earlier: $x \leftarrow x - \frac{f(x)}{f'(x)}$. It's a jump to where the touching line meets 0.

Tests first: `root(2)` agrees with `@sqrt(2)` after 6 steps, starting from 2. Also for 0.01, for 1, and for a million, but how many steps does it take there? What should happen at 0, and with a negative number?

If you'd like more: work out sine with a series. Its slope at 0 is 1, its bend 0, the next one −1, the next 0, and then it all repeats. So which parts are left? Write it, and compare it with `@sin` from 0 to 100. It gets worse and worse. Why, and what can you do about it with what you know about waves?

```sh
zig build test --summary all
```
