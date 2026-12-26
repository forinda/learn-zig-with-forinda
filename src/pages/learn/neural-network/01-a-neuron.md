---
title: "A neuron"
description: "Check your understanding of weights and a bias, the dot product, the line a neuron draws, and what one neuron cannot do."
group: "A neural network"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-neuron
competency: "I can work out and check the mathematics a network learns with"
---

# A neuron

**Read first:** [A neuron](/projects/neural-network/01-a-neuron) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does a weight near 0 say about its input?
- [ ] The input is a reason for no
- [x] The input doesn't matter to this neuron
- [ ] The input is missing
- [ ] The neuron is broken

Whatever the input is, it adds almost nothing to the sum. A reason for no would be a *negative* weight.
:::

::: quiz A neuron for "both" has weights 1 and 1 and a bias of -1.5. What does a bias of -0.5 make it?
- [ ] "neither"
- [ ] "exactly one"
- [x] "at least one"
- [ ] Always yes

The bias sets how much evidence is enough. One input is now: 1 - 0.5 is above 0.
:::

::: quiz Why can no neuron answer "exactly one of the two"?
- [ ] The search didn't try enough weights
- [x] Its yes and no are divided by one straight line, and no line has both yes corners on one side alone
- [ ] It needs a larger bias
- [ ] Two inputs are too few

The search only suggests it. Adding up the inequalities proves it.
:::

::: quiz Two vectors are at right angles. What is their dot product?
- [ ] 1
- [x] 0
- [ ] -1
- [ ] The product of their lengths

The cosine of a right angle is 0. They have nothing in common, in the sense a neuron measures.
:::

## Predict

```zig
const total = dot(&.{ 2, 0, 1 }, &.{ 1, 5, -3 });
```

::: quiz What is `total`?
- [x] -1
- [ ] 3
- [ ] 4
- [ ] 8

2 × 1 + 0 × 5 + 1 × (-3) = -1. The largest weight, 5, did nothing: its input is 0.
:::

## Fix it

```zig
return dot(inputs, n.weights) + n.bias;
```

```text
src/neuron.zig:21:20: error: array literal requires address-of operator (&) to coerce to slice type '[]const f32'
        return dot(inputs, n.weights) + n.bias;
                   ^~~~~~
```

::: quiz What does `dot` want?
- [ ] A `[2]f32`, so its parameters should change
- [x] A slice: `dot(&inputs, &n.weights)`, the arrays' addresses
- [ ] A pointer to one f32
- [ ] The arrays converted to f64

`dot` works for any length because it takes slices. `&` of an array becomes one.
:::

## Build it

### Exercise

A neuron with any number of inputs: `Neuron(3)` is a type with three weights (a function that returns a type, with a
`comptime` parameter). Use it for a rider who attacks when at least two of three things are true. Tests first: all
eight cases.

```sh
zig build test --summary all
```
