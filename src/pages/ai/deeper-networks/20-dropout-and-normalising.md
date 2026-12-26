---
title: "Dropout and normalising"
description: "Two helpers for deeper networks: neurons that are switched off at random so that none is indispensable, and layers whose numbers are kept in range. What each of them does, and when it doesn't help."
group: "Deeper networks"
order: 3
step: 20-dropout-and-normalising
---

# Dropout and normalising

The more layers a network has, the more can go wrong. It has so many weights that it learns every row by heart. And the numbers on their way through the layers get smaller and smaller, or run into the ends of the bend. There's a well-known helper against each of these, and you'll find both in nearly every large network.

## Dropout: nobody is indispensable

Imagine a team in which one person knows everything. As long as that person is there, all is well. But if at each meeting half the team is missing, and always a different half, everybody has to know a bit of everything.

That's **dropout**. While the network learns, each neuron is switched off with a certain probability, drawn anew for each step and each row. So no neuron can rely on one particular other neuron.

<play-dropout />

If half of them are missing, the next layer only gets half as much. That's why those that are left are made larger to make up for it, by $\frac{1}{1 - 0.5} = 2$. Then the sum is right on average.

And **when you use** the network, all neurons are there. Dropout only happens while learning.

Does it help? Here are 60 points of the [half moons](/ai/learning-from-data/14-train-validate-test), and a network that's far too large for them:

```text
60 rows, 2 layers of 32 neurons, 500 steps
  off   loss on what it learned   loss on others   right on others
   0%                     0.002            1.193             77.3%
  20%                     0.151            0.381             87.8%
  50%                     0.306            0.283             91.4%
  80%                     0.465            0.362             85.1%
```

Without dropout, the network learns all 60 by heart: the loss is 0.002. On others it's 1.193, much worse than tossing a coin with 0.693. It's sure, and often wrong. With 50%, it does worse on what it learned, and much better on everything else. That's a cure for [overfitting](/ai/learning-from-data/15-overfitting), and like the others, it has a dial that you can turn too far. At 80%, there isn't enough left to learn with.

You can also look at it like this: at each step, another small network learns, made of the neurons that are left. In the end, they all vote together. You know from the [forest](/ai/learning-from-data/16-trees-and-forests) why that's good.

If you have more than enough data, you don't need dropout. The largest language models hardly use it.

## What happens to the numbers in between

Now to the second trouble. Send some numbers through ten layers and look at each one:

<play-layers />

```text
standard deviation in each of 10 layers
plain x 0.5 0.360 0.141 0.073 0.032 0.017 0.008 0.003 0.002 0.001 0.000
plain x 1   0.533 0.421 0.335 0.319 0.313 0.259 0.216 0.213 0.190 0.167
plain x 3   0.749 0.813 0.837 0.861 0.855 0.834 0.850 0.836 0.844 0.858
```

If the weights are only half as large as they should be, everything halves with each layer. After ten layers, nothing is left. Whatever goes in, 0 comes out. If they're three times too large, nearly every number sticks to −1 or 1, where tanh is flat and has no slope.

You can choose the weights well at the start, by $\frac{1}{\sqrt{n}}$ as in [Backpropagation](/projects/neural-network/06-backpropagation#weights-that-start-different). But then the network learns, and all weights change.

## Keeping the numbers in range

So don't hope. Do it. In [Linear regression](/ai/learning-from-data/12-linear-regression#scaling), you moved each input to the mean 0 and the standard deviation 1. You can do the same between the layers, with the sums of all neurons for one row:

$$
z_{\text{new}} = \frac{z - \text{mean}}{\text{deviation}}
$$

<play-level />

It's called **layer normalisation**. However much the row was moved or stretched, afterwards you can't tell. What's left is the pattern: which neuron has more, and which has less.

```text
level x 0.5 0.612 0.611 0.661 0.613 0.654 0.641 0.645 0.626 0.639 0.638
level x 1   0.629 0.633 0.625 0.620 0.627 0.622 0.624 0.649 0.640 0.626
level x 3   0.651 0.649 0.633 0.632 0.640 0.636 0.655 0.650 0.636 0.628
```

Every layer now looks like every other, no matter how large the weights are.

But perhaps a neuron needs larger numbers? So each one gets two more weights of its own, one to stretch and one to move. At first they change nothing, and then they're learned like all the others.

(There's also **batch normalisation**. It takes the mean of one neuron over all rows of a batch, instead of all neurons of one row. It's common in networks for pictures. But then the answer for one picture depends on which others are in the batch.)

## Does it always help?

No, and it's worth looking closely. Ten layers, and weights that are too small, right, or too large at the start:

```text
loss after 200 steps, 10 layers of 16 neurons
weights x     plain     level
      0.1     0.693     0.421
      0.3     0.292     0.321
        1     0.036     0.272
        3     0.004     0.118
       10     0.300     0.166
```

With 0.1, the plain network learns nothing at all. 0.693 is a coin. The levelled one gets going. With 10, it does better too. But in between, the plain one is **faster**, and by a lot. With good weights, a small network and Adam, there was nothing to repair. And levelling throws something away: how large a row was as a whole.

So what do you get? Safety. The levelled network learned something from every start. In a network with a hundred layers that learns for weeks, that's worth a great deal, because there's always something that gets out of hand. In a small one, try both.

That goes for every trick you read about. Measure it with your own data, and with more than one seed.

::: tip Try it
In the second figure, look for the largest weights where the plain network still has something other than −1 and 1 in its last layer. Then switch on the levelling, and try the same again.
:::

## In the project

For dropout, you don't need a new operation. It's a multiplication by a grid of zeros and twos, and the [graph](/ai/deeper-networks/18-autograd) finds the slopes on its own: a neuron that's off gets the slope 0.

<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/steady.zig#dropout

Levelling is new in the graph. Forwards, it's what you'd expect:

<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/graph.zig#level

Backwards, there's a nice idea in it. If you move all numbers of a row together, nothing changes at the end. And if you stretch them all, nothing changes either. So these two directions can't have a slope, and they're taken out:

<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/graph.zig#level-back

And the network that has both:

<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/steady.zig#steady

```sh
zig build run -- drop     # neurons are switched off, and the sum stays the same on average
zig build run -- layers   # the numbers in 12 layers, plain and levelled
zig build run -- level    # a row is moved and stretched, and levelled
```

Without a mode, it trains 14 networks. That takes about ten seconds, or two with `-Doptimize=ReleaseFast`.

The second test is the most important one for dropout: when the network is used, it gives the same answer every time.

<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/steady.zig#test

`steady.zig` is new in this step, and `graph.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/20-dropout-and-normalising`.

::: code-group
<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/steady.zig [steady.zig]
<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/20-dropout-and-normalising/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/deeper-networks/20-dropout-and-normalising) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
