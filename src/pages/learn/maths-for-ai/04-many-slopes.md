---
title: "Many slopes at once"
description: "Check your understanding of partial derivatives, the gradient, directions, and walking downhill."
group: "Maths for AI"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 04-many-slopes
competency: "I can work out a gradient, say which way it points, and walk downhill along it"
---

# Many slopes at once

**Read first:** [Many slopes at once](/ai/maths-for-ai/04-many-slopes) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz f(x, y) = x² × y. What's the slope for x, while y holds still?
- [ ] 2x
- [x] 2x × y
- [ ] x²
- [ ] 2x + 1

y is just a fixed number that x² is multiplied by, so it stays there as a factor. x² would be the slope for y.
:::

::: quiz The gradient at a place is 3, -4. Which way does it go down the fastest?
- [ ] To 3, -4
- [x] To -3, 4
- [ ] To 4, 3
- [ ] You can't know without measuring all directions

The gradient points straight uphill, so go the opposite way. 4, 3 is at right angles to it: there the height stays the same.
:::

::: quiz In the long valley, why can't you simply take a very large rate?
- [ ] The flat direction would be too fast
- [ ] The gradient would be 0
- [x] In the steep direction, each step would jump over the bottom and land higher on the other side
- [ ] The rate must be smaller than the height

The steepest direction limits the rate, and the flattest one then takes long.
:::

::: quiz The gradient is 0 at a place. What do you know for certain?
- [ ] It's the lowest point of all
- [ ] It's a lowest point, but perhaps there's a lower one elsewhere
- [ ] It's a saddle point
- [x] Only that the land is level right there

A bottom, a top and a saddle are all level.
:::

## Predict

```zig
const x: Value(2) = .variable(3, 0);
const y: Value(2) = .variable(4, 1);
const z = x.times(y).plus(x);
```

::: quiz What is `z.slopes`?
- [ ] 4, 3
- [x] 5, 3
- [ ] 1, 1
- [ ] 4, 4

xy + x has the slope y + 1 for x, so 5, and the slope x for y, so 3.
:::

## Fix it

`step` should walk downhill:

```zig
return .{ p[0] + rate * slopes[0], p[1] + rate * slopes[1] };
```

```text
error: 'gradient.test.downhill to the bottom' failed:
       actual 949526382.3023096, not within absolute tolerance 0.000001 of expected 0
```

::: quiz What happened?
- [ ] The rate is too large
- [ ] The gradient is wrong
- [x] It walks uphill, and in a bowl it gets steeper and steeper up there
- [ ] 200 steps aren't enough

The gradient points uphill, so it has to be taken away: `p[0] - rate * slopes[0]`. If a loss grows while your network learns, look for a wrong sign first, and then at the rate.
:::

## Build it

### Exercise

Build the step: `Value(count)` with a list of slopes, the gradient, and the walk. Then let it learn something. Four rides, as in [Learning](/projects/neural-network/02-learning):

| Kilometres | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| Minutes | 1 | 3 | 5 | 7 |

You're looking for a line $wx + b$ through them. So the two numbers that go in are now $w$ and $b$, and the height is the loss: for each ride, take the mistake squared, and then the average. Write it as a land, with `Value(2)`, and walk downhill from 0, 0.

Tests first: at 0, 0 the loss is 21 and the gradient -17, -8, as on the page there. After 500 steps with rate 0.1, it has found 2 and 1. From which rate on does it fly away?

If you'd like more: awalker in the fog feels only the slope under their feet. A ball that rolls also has its speed. Give the walk a memory: `speed = 0.9 * speed - rate * slope`, and then the step is the speed. It's called **momentum**. Compare both in the long valley, each with the best rate you can find. How many steps does each need until it's lower than 0.001? And does the ball always stop in the hollow it reaches first?

```sh
zig build test --summary all
```
