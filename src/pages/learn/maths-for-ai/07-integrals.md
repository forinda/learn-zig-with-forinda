---
title: "Integrals"
description: "Check your understanding of areas from strips, why an integral undoes a derivative, and chance as an area."
group: "Maths for AI"
order: 7
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 07-integrals
competency: "I can add up an area from strips, and say what a density has to do with chance"
---

# Integrals

**Read first:** [Integrals](/ai/maths-for-ai/07-integrals) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A curve is 4 high everywhere. How large is the area under it from 2 to 5?
- [ ] 4
- [ ] 8
- [x] 12
- [ ] 20

It's a rectangle, 3 wide and 4 high.
:::

::: quiz You take twice as many strips, with the height in the middle. How wrong is the area now?
- [ ] Just as wrong
- [ ] Half as wrong
- [x] About a quarter as wrong
- [ ] It's exact

At the left edge it would be half as wrong. In the middle, too much and too little nearly even out.
:::

::: quiz The area under a curve so far is at its highest. What's the curve doing there?
- [ ] It's at its highest as well
- [x] It goes through 0, from above to below
- [ ] It's at its lowest
- [ ] It's 1 high

The curve is the slope of the area. At a top the slope is 0, and after it, less than nothing is added.
:::

::: quiz A density is 3 high at a place. Is that a mistake?
- [ ] Yes, no chance is more than 1
- [ ] Yes, the area would be 3
- [x] No, only the whole area has to be 1, and a narrow curve can be high
- [ ] No, but only if it's below 0 elsewhere

The chance is height times width. A curve 3 high and a third wide has the area 1. Below 0 a density never goes.
:::

## Predict

```zig
fn line(x: f64) f64 {
    return x - 1;
}
const a = area(line, 0, 2, 4);
```

::: quiz What is `a`?
- [x] 0
- [ ] 1
- [ ] 2
- [ ] -1

The strips are -0.75, -0.25, 0.25 and 0.75 high. As much lies below 0 as above it.
:::

## Fix it

`area` should take the middle of each strip:

```zig
for (0..strips) |i| sum += function(from + @as(f64, @floatFromInt(i)) * wide) * wide;
```

```text
error: 'integral.test.areas you know from school' failed:
       actual 8.986504499999997, not within absolute tolerance 0.00001 of expected 9
```

::: quiz What's missing?
- [ ] The last strip
- [ ] More strips
- [x] Half a strip: `(i + 0.5) * wide` is the middle, `i * wide` the left edge
- [ ] The width, squared

With 1000 strips it looks nearly right. So a test needs a tolerance that tells the two apart, or it checks how fast the mistake shrinks, as the second one does.
:::

## Build it

### Exercise

Build the step: `area`, the bell curve, and the chance for a range.

Then turn the question round: below which number do 97.5% of all numbers lie? You've got everything for it. The area below $x$ is a function, you're looking for the place where it's 0.975, and you know its slope: that's the height of the bell. So take [Newton's method](/learn/maths-for-ai/05-curvature#exercise) for a zero.

Tests first: `below(0.5)` is 0, `below(0.95)` is 1.64485, and `below(0.975)` is 1.95996. Begin at 0. After how many steps is it exact to 5 places? Why does it take almost three times as many for 0.9999999, far out where the bell is low?

```sh
zig build test --summary all
```

## Stretch

Strips are fine for one number. With two you need little columns, 100 × 100 of them. With 10 numbers it would be 100 to the power of 10, and nobody can wait for that. Take random points instead: draw a million points in a cube with 10 dimensions and the side 2, and count how many lie in the ball in it, less than 1 from the middle. The cube has the volume 2 to the power of 10. How large is the ball, and how good is your answer after 100, 10,000 and a million points? This is called the **Monte Carlo method**. Compare your result with $\frac{\pi^5}{120}$. What surprises you about balls with many dimensions?
