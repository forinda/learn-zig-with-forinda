---
title: "Layers"
description: "Many neurons at once as one matrix multiplication, why layers need a bend between them, two layers answering the question one neuron can't, and counting a network's weights."
group: "A neural network"
order: 4
step: 04-layers
---

# Layers

One neuron draws one straight line. The question it couldn't answer needs two, and something to combine them. That's
a network: neurons side by side, and more neurons reading their answers.

## Neurons side by side

A **layer** is many neurons reading the same inputs, each with weights of its own. Put the weights in a matrix, with a
row for each input and a **column for each neuron**:

```text
                    neuron 1  neuron 2  neuron 3
          input 1      0.5       1         0
          input 2     -1         0         2

[1, 2] × weights = [1×0.5 + 2×(-1),  1×1 + 2×0,  1×0 + 2×2] = [-1.5, 1, 4]
```

Each number of the answer is one neuron's dot product. So a whole layer is the matrix multiplication from
[the last step](/projects/neural-network/03-arrays), plus a bias for each neuron:

```text
sums = inputs × weights + biases
```

<<< @/code/projects/neuro/steps/04-layers/src/layer.zig#layer

`forward` is the fast order of the loops, for one row of inputs. The assert checks the shapes: a layer with 24 inputs
given 23 numbers stops there, with a line number, instead of reading the wrong weights.

## The mathematics: why a bend

Suppose the second layer reads the first one's sums directly. Leave the biases out for a moment:

```text
between = x × W₁
out     = between × W₂  =  (x × W₁) × W₂  =  x × (W₁ × W₂)
```

Grouping doesn't matter when multiplying matrices, so the two weight matrices could be multiplied once, beforehand,
into one. **Two layers do nothing that one layer couldn't.** With single numbers you can see it at a glance: put
`2x + 1` into `3y + 4` and you get `6x + 7`, another straight line. Ten layers, or a hundred, would still be one.

The cure is to put something between them that isn't a straight line: an **activation function**, applied to every
number on its own. Two common ones:

| sum | -2 | -0.5 | 0 | 0.5 | 2 |
|---|---|---|---|---|---|
| **ReLU**, `max(0, x)` | 0 | 0 | 0 | 0.5 | 2 |
| **tanh**, squeezed between -1 and 1 | -0.964 | -0.462 | 0 | 0.462 | 0.964 |

ReLU is a line with one corner in it:

<<< @/code/projects/neuro/steps/04-layers/src/layer.zig#relu

One corner sounds like little. But a layer adds up many of them, each at a different place, and with enough corners
you can bend a line into any shape you like, as closely as you like. That's proved, for networks with one hidden
layer: it's called the **universal approximation theorem**. It says good weights exist. It doesn't say how to find
them: that's [backpropagation](/projects/neural-network/06-backpropagation).

## Exactly one, with two layers

Here is the question from [step 1](/projects/neural-network/01-a-neuron) with weights chosen by hand. Two neurons read
`a` and `b`, and a third reads those two:

```text
first  = relu(a + b)          how many are true: 0, 1 or 2
second = relu(a + b - 1)      how many past the first: 0, 0 or 1
answer = first - 2 × second
```

Work it through for all four:

| a | b | first | second | first - 2 × second |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 |
| 0 | 1 | 1 | 0 | 1 |
| 1 | 0 | 1 | 0 | 1 |
| 1 | 1 | 2 | 1 | 0 |

The corner in `second` does the work: it's silent until both are true, then takes the answer back down. The layer in
the middle is called **hidden**, because its numbers are neither the inputs nor the answer. It turned the question
into one that a single neuron can answer, and that's what hidden layers are for.

## Counting the weights

A layer with `i` inputs and `n` neurons has `i × n` weights and `n` biases. For the network above:

```text
hidden   2 × 2 + 2 = 6
output   2 × 1 + 1 = 3        9 numbers in all
```

People call these **parameters**, and a model's size is how many it has. The tagger at the end of this project has
1,223. You chose 9 by hand; nobody could choose 1,223.

::: tip Try it
Change the second neuron's bias from -1 to 0. Work out the four answers on paper first, then run it.
:::

## In the project

The two layers, with the hand-chosen weights:

<<< @/code/projects/neuro/steps/04-layers/src/layer.zig#xor

```text
$ zig build run
a b   exactly one?
0 0   0
0 1   1
1 0   1
1 1   0
```

<<< @/code/projects/neuro/steps/04-layers/src/layer.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/04-layers/src/layer.zig [layer.zig]
<<< @/code/projects/neuro/steps/04-layers/src/matrix.zig [matrix.zig]
<<< @/code/projects/neuro/steps/04-layers/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/04-layers/build.zig [build.zig]
<<< @/code/projects/neuro/steps/04-layers/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/04-layers) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
