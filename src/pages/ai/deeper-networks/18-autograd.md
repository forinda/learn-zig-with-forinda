---
title: "Autograd"
description: "A program that writes down every operation while it calculates, and then finds all slopes by itself: the graph, the way back, numbers that are used twice, and a network without a single slope in its code."
group: "Deeper networks"
order: 1
step: 18-autograd
---

# Autograd

In [Backpropagation](/projects/neural-network/06-backpropagation), you worked out the slopes of a network with a pen, and then wrote them down as code. It works. But as soon as you change something in the network, another bend, another layer, another loss, you have to start all over again. And one wrong sign is enough to make it learn badly without telling you.

In this stage, you'll build many kinds of networks. So first, build a tool that finds the slopes of **any** calculation by itself. PyTorch and all the others have such a tool at their heart. It's called **autograd**, for automatic gradients.

## Every calculation is a graph

A program does one small thing after another: multiply, add, bend. Each result comes from one or two earlier ones. If you write down for each result what it came from, you get a **graph**:

<play-graph />

It's the neuron from [Backpropagation](/projects/neural-network/06-backpropagation#one-neuron-by-hand): $w = 0.5$, $x = 2$, $b = -0.4$, and the answer should be 1.

- **Forward**: from left to right, each box gets its value.
- **Backward**: from right to left, each box gets its slope. That's the answer to the question: if this number were a little larger, how fast would the last one change?

The last box has the slope 1. Of course: if the loss grows by a bit, then the loss grows by just that bit.

## Each operation knows its own little part

Here's the idea that makes it all work. No operation has to know the whole network. It gets the slope $s$ of its result, and passes it on to the numbers it came from. All it needs for that is its own rule, and there are few of them:

| operation | what it passes on |
| --- | --- |
| $a + b$ | $s$ to both |
| $a \times b$ | $s \times b$ to $a$, and $s \times a$ to $b$ |
| $\tanh(a)$ | $s \times (1 - \tanh(a)^2)$ |
| everything below 0 becomes 0 | $s$ if $a > 0$, otherwise 0 |

This is the [chain rule](/ai/maths-for-ai/02-derivatives), one link at a time. A plus passes the slope on unchanged. A times swaps: each side gets the value of the **other** one. That's why the slope for a weight is 0 if its input is 0. However much you change that weight, nothing happens.

```text
result     value    slope
x          2.000   -0.329
w          0.500   -1.318
b         -0.400   -0.659
w x        1.000   -0.659
z          0.600   -0.659
a          0.537   -0.926
a - 1     -0.463   -0.926
loss       0.214    1.000
```

The same numbers as by hand, -1.318 and -0.659. But this time, nobody has worked them out.

## Used twice

There's one trap. What if a number is used more than once? In $x^2 + x$, the $x$ goes two ways to the end. If you change it, the result changes along both of them. So the slopes **add up**:

<play-twice />

For $x = 3$, through the square it's $2 \times 3 = 6$, and directly 1. Together, that's 7. A program that **sets** the slope instead of adding to it would only remember the last path. This is one of the most common mistakes in such an engine, and you don't notice it for small networks where nothing is used twice.

It also follows that the order matters. A box may pass on its slope only when everything that uses it has already added its share. Luckily, that's easy. Every result was written down after the numbers it came from. So go through the list **from the back**, and it's always right.

## Whole layers at once

A box for every single number would be slow. A network of 114 weights with 200 examples would need tens of thousands of them. So each box holds a whole grid of numbers: all examples in rows, and all neurons in columns. Then a layer is just two operations, `dot` and `add`.

`dot` is the only one that takes some thought. A weight $w_{kc}$ gets multiplied by the inputs of all examples, so it collects from all of them:

$$
\text{slope of } w_{kc} = \sum_{\text{examples } r} s_{rc} \times x_{rk}
$$

It's the same rule as for $a \times b$, only added up. You've already seen it in [a whole layer](/projects/neural-network/06-backpropagation#the-mathematics-a-whole-layer).

## A network without slopes

And now it pays off. This network has three layers, learns, and there's not a single slope in its code:

<play-network />

```text
a network with 2, 8, 8 and 2: 114 weights and biases
steps    loss
    0  0.6928
   50  0.1175
  100  0.0294
  150  0.0143
  200  0.0089
  250  0.0063
  300  0.0048
```

At step 0, the loss is about $\ln 2 = 0.693$, as you know from [Logistic regression](/ai/learning-from-data/13-logistic-regression). It has two answers and no idea.

What does it cost? The way back takes about as long as the way forward, or twice that. And there's the memory: every value has to be kept until the way back, since `times` and `tanh` still need it. That's why training a large network takes much more memory than using it.

### Why backwards?

In [Many slopes](/ai/maths-for-ai/04-many-slopes), each number carried its slopes along with it, from the front to the back. That works too. But then each number needs one slope for **every** weight. Going backwards, each number needs only one, because there's just one end: the loss. A million weights and one loss, so backwards it is.

::: tip Try it
In the first figure, set $w$ to 2 and $x$ to 3. The neuron is sure and nearly right. What happens to the slopes for $w$ and $b$? Then set $w$ to −2: now it's sure and wrong. Why are the slopes small again? You've met this in [Logistic regression](/ai/learning-from-data/13-logistic-regression#sure-and-wrong).
:::

## In the project

A node in the graph is a grid of numbers and a note on where it came from:

<<< @/code/projects/ai/steps/18-autograd/src/graph.zig#graph

Each operation calculates and writes itself down:

<<< @/code/projects/ai/steps/18-autograd/src/graph.zig#forward

And here are all the slopes that you'll need for a long time. Each one stands on its own, and every one of them has a `+=`:

<<< @/code/projects/ai/steps/18-autograd/src/graph.zig#backward

The network on top of it only says what gets calculated. The graph is built again for each step, and then thrown away:

<<< @/code/projects/ai/steps/18-autograd/src/network.zig#network

```sh
zig build run -- back   # values forward, slopes backward
zig build run -- ring   # a network learns a ring
```

<<< @/code/projects/ai/steps/18-autograd/src/main.zig#neuron

The last test mixes all the operations into one calculation, and compares every slope with a measured one. If you add an operation, add it there too:

<<< @/code/projects/ai/steps/18-autograd/src/graph.zig#test

`graph.zig` and `network.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/18-autograd`.

::: code-group
<<< @/code/projects/ai/steps/18-autograd/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/18-autograd/src/network.zig [network.zig]
<<< @/code/projects/ai/steps/18-autograd/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/deeper-networks/18-autograd) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
