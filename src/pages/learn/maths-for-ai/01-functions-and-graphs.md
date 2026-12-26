---
title: "Functions and graphs"
description: "Check your understanding of functions, graphs, the straight line, the square, e to the power of x and the logarithm."
group: "Maths for AI"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 01-functions-and-graphs
competency: "I can read a function's graph, turn a formula into code, and undo a power with a logarithm"
---

# Functions and graphs

**Read first:** [Functions and graphs](/ai/maths-for-ai/01-functions-and-graphs) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A straight line has `w` = -3 and `b` = 5. What happens to y when x goes from 10 to 11?
- [x] It goes down by 3
- [ ] It goes up by 2
- [ ] It goes down by 25
- [ ] It depends on `b`

One to the right is always `w` up, wherever you are, and -3 up is 3 down. `b` only moves the whole line.
:::

::: quiz You add the growth in more and more parts. What happens to the result?
- [ ] It grows without end
- [ ] It stays at 2
- [x] It grows, but never past e, about 2.718
- [ ] It goes up and down around e

12 parts give 2.613, 365 give 2.715 and a million give 2.71828.
:::

::: quiz Which of these can `@exp(x)` never be, in maths?
- [ ] 0.001
- [ ] 1
- [ ] A million
- [x] -2

It's above 0 for every x. That's also why there's no logarithm of -2: no power of e gives it.
:::

::: quiz Why does a program add logarithms instead of multiplying chances?
- [ ] Adding is more exact than multiplying
- [x] The product soon gets too small for an `f32` and becomes 0, but the sum is an ordinary number
- [ ] Chances can be negative
- [ ] `@log` is faster than a multiplication

After 150 times 0.5, an `f32` is 0. The sum of the logarithms is about -104 then.
:::

## Predict

```zig
const a = @log(@as(f64, 2.0)); // about 0.693
const b = @log(@as(f64, 5.0)); // about 1.609
const c = @exp(a + b);
```

::: quiz What is `c`, apart from rounding?
- [ ] 2.302
- [ ] 7
- [x] 10
- [ ] 32

Adding logarithms is multiplying the numbers: ln 2 + ln 5 = ln 10. `@exp` undoes the logarithm, and 10 is left.
:::

## Fix it

`dot` should do nothing when a place isn't in the window. Someone wrote the check like this:

```zig
if (x < w.left or x > w.right or y < w.low or y > w.high) return;
```

Three graphs are fine. With `ln`, the test crashes:

```text
error: 'plot.test.a graph stops where the function has no answer' terminated with signal ABRT with stderr:
panic: index out of bounds: index 9223372036854775808, len 17
```

::: quiz Why does this place get past the check?
- [ ] y is `-inf`, and that's not below `w.low`
- [ ] x is outside the window
- [x] y is `nan`, and every comparison with `nan` is false, so nothing says "return"
- [ ] The window is too small

The other way round it works: `if (!(x >= w.left and x <= w.right and y >= w.low and y <= w.high)) return;`. Now a place has to prove that it's inside, and `nan` can't.
:::

## Build it

### Exercise

Build the step: the four functions, your own `ln`, and the plotter. Then add a fifth function that networks use a lot:

$$
\text{sigmoid}(x) = \frac{1}{1 + e^{-x}}
$$

It squeezes every number in between 0 and 1. Before you plot it, work out on paper: what's it for x = 0? Where does it go when x is very large, or very negative?

Tests first: `sigmoid(0)` is 0.5. `sigmoid(x)` and `sigmoid(-x)` make 1 together, for many x. It never leaves 0 to 1, not even for x = 1000 or -1000.

```sh
zig build test --summary all
```

## Stretch

Write the way back from `sigmoid`: a function that gets y and gives x. You can find it like our `ln`, by halving. But there's also a formula, and you can work it out: start at $y = 1 / (1 + e^{-x})$, and turn it round step by step until x stands alone. Then test that both ways agree.
