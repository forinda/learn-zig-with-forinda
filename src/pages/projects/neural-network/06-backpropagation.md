---
title: "Backpropagation"
description: "How a network finds the slope for every weight in one pass backwards: the chain rule through two layers, worked by hand, then with matrices, checked against measured slopes, and a network that learns what one neuron can't."
group: "A neural network"
order: 6
step: 06-backpropagation
---

# Backpropagation

In [step 2](/projects/neural-network/02-learning) a line found its own two numbers by walking downhill. A network can
learn the same way, if you know the loss's slope for every weight. For the last layer that's easy. But a weight in the
first layer doesn't touch the loss: it changes a sum, which is bent, which goes into every neuron of the next layer,
which changes the scores, the probabilities, and only then the loss.

You could measure each slope by moving each weight. A network of 1,223 weights would need 2,446 runs for one step.
**Backpropagation** finds all of them in one pass, at about the cost of one or two runs. It's the chain rule, done in the right
order.

This is the hardest page of the project. Take it with a pen.

## One neuron, by hand

One input `x` = 2, a weight `w` = 0.5, a bias `b` = -0.4, tanh as the bend, and an answer that should be 1. The loss is
the squared mistake. **Forward**, keep every result on the way:

```text
z = w × x + b      = 0.5 × 2 - 0.4   =  0.6
a = tanh(z)                          =  0.537
loss = (a - 1)²                      =  0.214
```

**Backward**, start at the loss and ask at each step: how fast does the loss change when *this* changes?

```text
slope for a  =  2(a - 1)                     = -0.926
slope for z  =  slope for a × (1 - a²)       = -0.926 × 0.712  = -0.659
slope for w  =  slope for z × x              = -0.659 × 2      = -1.318
slope for b  =  slope for z × 1              = -0.659
```

Each line is the one above times one more link of the chain. `1 - a²` is tanh's own slope, a rule to look up like
`2x` for `x²`. It's handy that it's written with `a`, which you already have.

Move each number against its slope, with a rate of 0.1: `w` becomes 0.632 and `b` becomes -0.334. Forward again, the loss is 0.073,
down from 0.214. That's learning.

Notice the order. The slope for `z` was found once and used twice, for `w` and for `b`. In a network, the slope for a
hidden neuron is used for all of its weights. Going backwards means nothing is worked out twice, and that's the whole
trick.

## The mathematics: a whole layer

Now a layer: `sums = inputs × weights + biases`. Suppose the slope for each sum is already known, from the layer
after it. Call it `s`. One weight `wᵢₙ`, from input `i` to neuron `n`, appears in one sum only, multiplied by `xᵢ`. So:

```text
slope for wᵢₙ  =  sₙ × xᵢ
slope for bₙ   =  sₙ
```

An input is different: `xᵢ` goes into **every** neuron's sum. It changes the loss along every one of those paths, and
the effects add up:

```text
slope for xᵢ  =  s₁ × wᵢ₁ + s₂ × wᵢ₂ + …
```

It's the dot product of `s` and row `i` of the weights, and it is what the layer before needs, because this layer's inputs are its outputs.

<<< @/code/projects/neuro/steps/06-backpropagation/src/layer.zig#backward

Read it beside `forward`. Forward sent `x` through the weights to the sums; backward sends `s` through the *same*
weights the other way. With matrices, NumPy would say `inputs.T @ s` and `s @ weights.T`.

The slopes are added (`+=`), not set: several examples can each add theirs before one step.

## The mathematics: where it starts

The slopes for the scores come from softmax and the loss together. Put the two formulas into one, for the right answer
`r`, and use what logarithms do to a division:

```text
loss = -ln(e^zᵣ / (e^z₁ + … + e^zₙ))
     = -zᵣ + ln(e^z₁ + … + e^zₙ)
```

Take the slope for one score `zᵢ`. The first part, `-zᵣ`, gives -1 if `i` is the right answer, and 0 if not. For the
second, two more rules: the slope of `ln(u)` is `1/u`, and `e^z` is its own slope (that's what's special about `e`).
By the chain rule:

```text
slope of ln(e^z₁ + … + e^zₙ) for zᵢ  =  1 / (e^z₁ + … + e^zₙ) × e^zᵢ  =  pᵢ
```

which is softmax again. Together:

```text
slope for zᵢ  =  pᵢ - 1   for the right answer
                 pᵢ       for the others
```

**The probability, minus what it should have been.** With the probabilities 0.705, 0.259 and 0.035, and the first one
right, the slopes are -0.295, 0.259 and 0.035. Going downhill raises the first score and lowers the other two, each as
much as it was wrong. When the network is certain and right, they're all 0 and it stops changing.

<<< @/code/projects/neuro/steps/06-backpropagation/src/net.zig#backward

Six lines: the start, back through the output layer, through the bend, and through the hidden layer.

## Weights that start different

`Layer.init` fills the weights with random numbers now. Two questions: why random, and how large?

**Random**, because equal neurons stay equal. If every weight starts the same, every hidden neuron computes the same
sum, gets the same slope, and takes the same step, forever. Eight neurons do the work of one. Trying it, with every
weight equal, the loss after 1,000 steps is still 0.50 and only three of the four cases are right: the best that one neuron could do.

**How large** comes from adding up random numbers. A random number's **variance** is the average of its square (when its own average is
0), and variances add. If each weight has variance `v` and each input is about 1 in size, a sum of `n` of them has
variance `n × v`. To keep it near 1, `v` must be `1/n`, so each weight is multiplied by `1/√n`:

<<< @/code/projects/neuro/steps/06-backpropagation/src/layer.zig#layer

Too large, and tanh is stuck at its flat ends, where its slope `1 - a²` is nearly 0 and nothing learns. Too small, and
the signal fades from layer to layer.

## Is it right?

A sign wrong in `backward` compiles, runs, and learns badly. So measure, as in step 2: move every weight a little both
ways, and compare.

<<< @/code/projects/neuro/steps/06-backpropagation/src/net.zig#gradient-check

This **gradient check** is the most useful test in the project. Change a `+` to a `-` anywhere in `backward` and it fails.

## It finds the weights

The four cases of "exactly one", and nothing else:

```text
$ zig build run
step    0: loss 0.7383
step  200: loss 0.0229
step  400: loss 0.0086
step  600: loss 0.0051
step  800: loss 0.0036
step 1000: loss 0.0027

a b   chance of exactly one
0 0   0.001
0 1   0.997
1 0   0.997
1 1   0.003
```

It starts near `ln(2)` = 0.693, the loss of a guess between two answers. In
[step 4](/projects/neural-network/04-layers) you chose weights for this by hand. Here nobody did.

::: tip Try it
Give the network 1 hidden neuron instead of 8, then 2, then 3. From how many does it learn all four? Try a few seeds
for each: with 2, it can depend on where it starts.
:::

## In the project

`src/net.zig` is the network: two layers, a bend between them, and probabilities at the end:

<<< @/code/projects/neuro/steps/06-backpropagation/src/net.zig#net

A step downhill, the same for every layer:

<<< @/code/projects/neuro/steps/06-backpropagation/src/layer.zig#descend

One pass over the four cases, and the training:

<<< @/code/projects/neuro/steps/06-backpropagation/src/net.zig#xor

<<< @/code/projects/neuro/steps/06-backpropagation/src/main.zig#train

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/06-backpropagation/src/net.zig [net.zig]
<<< @/code/projects/neuro/steps/06-backpropagation/src/layer.zig [layer.zig]
<<< @/code/projects/neuro/steps/06-backpropagation/src/probability.zig [probability.zig]
<<< @/code/projects/neuro/steps/06-backpropagation/src/matrix.zig [matrix.zig]
<<< @/code/projects/neuro/steps/06-backpropagation/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/06-backpropagation/build.zig [build.zig]
<<< @/code/projects/neuro/steps/06-backpropagation/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/06-backpropagation) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
