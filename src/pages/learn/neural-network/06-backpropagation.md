---
title: "Backpropagation"
description: "Check your understanding of the chain rule through layers, slopes for weights and inputs, random starts, and checking gradients."
group: "A neural network"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 06-backpropagation
competency: "I can work out and check the mathematics a network learns with"
---

# Backpropagation

**Read first:** [Backpropagation](/projects/neural-network/06-backpropagation) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why go backwards, from the loss to the first layer?
- [ ] The first layer has the most weights
- [x] Each layer needs the slope for its sums, which comes from the layer after it, so nothing is worked out twice
- [ ] Zig evaluates it that way
- [ ] To save memory

One pass gives every slope. Measuring them would take two runs for each weight.
:::

::: quiz What is the slope for one weight?
- [x] The slope for its neuron's sum, times the input it multiplies
- [ ] The weight times the rate
- [ ] The input's slope
- [ ] Always 1

The weight appears in one sum, multiplied by one input.
:::

::: quiz Why is an input's slope a sum?
- [ ] Inputs are vectors
- [x] The input goes into every neuron, and its effects through all of them add up
- [ ] To average the examples
- [ ] Because of the bias

It is the dot product of the slopes and that input's row of weights.
:::

::: quiz Every weight starts at the same value. What happens?
- [ ] It learns faster
- [ ] The loss is nan
- [x] Hidden neurons get the same slopes and stay equal, so many do the work of one
- [ ] The gradient check fails

That network can't learn "exactly one", however long it trains.
:::

## Predict

The probabilities are 0.7, 0.2 and 0.1, and the second answer is right:

```zig
@memcpy(slopes, probabilities);
slopes[1] -= 1;
```

::: quiz What are the slopes, and what will a step downhill do?
- [ ] 0.7, 0.2, 0.1: raise every score
- [x] 0.7, -0.8, 0.1: raise the second score and lower the others
- [ ] -0.7, 0.8, -0.1: lower the second score
- [ ] 0, 1, 0: only the second changes

The probability minus the target. Descent subtracts the slope, so a negative one goes up.
:::

## Fix it

```zig
n.forward(inputs);
n.backward(inputs, right, unused);
```

```text
src/net.zig:58:14: error: value of type '[]const f32' ignored
    n.forward(inputs);
    ~~~~~~~~~^~~~~~~~
src/net.zig:58:14: note: all non-void values must be used
```

::: quiz `forward` is called here for what it leaves in the net. How do you say so?
- [ ] `try n.forward(inputs)`
- [x] `_ = n.forward(inputs);`
- [ ] `const unused = n.forward(inputs);`
- [ ] Delete the line: it isn't needed

`backward` reads the values `forward` left behind, so the call is needed. `_ =` says the result is dropped on purpose.
:::

## Build it

### Exercise

A second hidden layer. `Net` holds a slice of layers, and `forward` and `backward` loop over them, with the bend after
every one but the last. Tests first: the gradient check on three layers, then "exactly one" again. (Write the check
before the loop. It will find your mistakes for you.)

```sh
zig build test --summary all
```
