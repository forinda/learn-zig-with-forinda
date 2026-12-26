---
title: "Batches and Adam"
description: "Why a network learns from a few examples at a time, how momentum gets through a narrow valley, and how Adam gives each weight a step size of its own."
group: "Deeper networks"
order: 2
step: 19-batches-and-adam
---

# Batches and Adam

With the [graph](/ai/deeper-networks/18-autograd), you get all slopes for free. Now it's about using them well. How many examples do you look at before you take a step? And how far do you go, and in which direction?

So far: all examples, and straight along the slope. For large networks, neither is any good.

## A few examples are enough

Suppose you have a million pictures. For one single step, you'd have to send all of them through the network. That's exact, but very slow.

The slope is an **average** over all examples. And you know from [Random samples](/ai/statistics/08-random-samples) that you don't have to ask everybody for an average. A small group is enough, if it's drawn at random. Such a group is called a **batch**:

<play-batch />

```text
the slope from all 2000 rows: 0.0014
rows   off by
   1   0.0286
   4   0.0138
  16   0.0073
  64   0.0034
 256   0.0017
```

It's the law with the square root again. Four times as many rows, and you're only half as far off. So a batch of 256 costs four times as much as one of 64, and isn't four times as good.

A step in a slightly wrong direction doesn't matter much, because the next batch is wrong in another way. What counts is how many steps you get for the same work. Here, every network has seen each of the 2000 rows five times:

```text
five rounds through 2000 rows, rate 0.2
rows in a batch   steps    loss
           2000       5  0.6727
            200      50  0.3866
             50     200  0.0593
             10    1000  0.0079
              1   10000  0.0009
```

The same work, and a world of difference. One round through all rows is called an **epoch**.

So why not always take a single row? Because a graphics card calculates 64 rows nearly as fast as one. And a single row can be so far off that you need a smaller rate. In practice, people take something between 32 and a few thousand. And shuffle the rows before each round. Otherwise, the first batch has only dogs in it, and the next one only cats.

## Momentum: a ball instead of a hiker

You know the trouble with [narrow valleys](/ai/maths-for-ai/05-curvature). Across the valley, it's steep, and along it, it's nearly flat. If the rate is small enough not to be thrown from side to side, you hardly get anywhere along the valley.

A ball does it better. It doesn't stop after each step, but keeps most of its speed. Pushes from the left and from the right cancel out. Small pushes that always go the same way add up:

$$
\text{speed} = 0.9 \times \text{speed} + \text{slope} \qquad w = w - \text{rate} \times \text{speed}
$$

If the slope always stays the same, the speed grows up to ten times the slope. So along the valley, you're ten times as fast.

<play-race />

## Adam: a step size for each weight

There's a second trouble. One rate for all weights doesn't fit if some slopes are large and others tiny. In [Linear regression](/ai/learning-from-data/12-linear-regression#scaling), you scaled the inputs. But deep inside the network, you can't do that beforehand.

So watch each weight for a while, and see how large its slopes usually are. Then divide by that. For each weight, **Adam** keeps two averages, one of the latest slopes and one of their squares:

$$
m = 0.9 \, m + 0.1 \, s \qquad v = 0.999 \, v + 0.001 \, s^2 \qquad w = w - \text{rate} \times \frac{m}{\sqrt{v}}
$$

$\sqrt{v}$ is the usual size of the slopes. So $\frac{m}{\sqrt{v}}$ has no size any more, only a direction and how sure you are:

- If all slopes point the same way, it's about 1, or −1. A full step.
- If they jump back and forth, $m$ is close to 0, but $v$ isn't. A tiny step.

<play-memory />

There's one more detail. Both averages begin at 0, so at first they're much too small. After one step, $m$ is only a tenth of the slope. So $m$ gets divided by $1 - 0.9^t$, and $v$ by $1 - 0.999^t$, where $t$ counts the steps. Work it out for a first slope of 4 and a rate of 0.1:

- $m = 0.4$, divided by $1 - 0.9 = 0.1$, gives 4.
- $v = 0.016$, divided by $0.001$, gives 16, and its root is 4.
- The step is $0.1 \times \frac{4}{4} = 0.1$.

The first step is always as large as the rate, whether the slope is 4 or 4000.

## Which one?

```text
both inputs alike, 400 steps with 50 rows
    rate   plain   momentum    Adam
   0.001   0.708      0.597   0.430
    0.01   0.593      0.061   0.004
     0.1   0.059      0.004   0.021
       1   0.004      0.042   0.468

one input 10 times smaller, 400 steps with 50 rows
    rate   plain   momentum    Adam
   0.001   0.687      0.594   0.433
    0.01   0.591      0.338   0.302
     0.1   0.336      0.283   0.001
       1   0.324      0.669   0.568
```

Look at the first table. Every one of them gets down to 0.004, with the right rate. So Adam isn't magic. If everything has the same size, plain steps are just as good, only with a rate that's 100 times as large.

In the second table, one input is ten times smaller. The plain way and momentum don't get below 0.28 with any of these rates. Adam doesn't mind. Its weights for the small input take the same large steps as all the others.

That's why nearly everybody starts with Adam, and with a rate of 0.001 for large networks. But you still have to choose the rate, and with 1, Adam fails completely. Try a few of them, each ten times as large as the last.

And don't forget: this is about how fast you get down on the data you learn from. Whether it's any good on [other data](/ai/learning-from-data/14-train-validate-test) is another question.

::: tip Try it
In the race, find a rate where plain steps get thrown from side to side, but don't fly away. What does the path look like at 100%? And at 105%?
:::

## In the project

`Batches` shuffles the numbers of the rows, never the rows themselves:

<<< @/code/projects/ai/steps/19-batches-and-adam/src/optimizer.zig#batches

And all three ways fit into one `Optimizer`. It has two numbers for each weight, so Adam needs three times the memory of the weights alone:

<<< @/code/projects/ai/steps/19-batches-and-adam/src/optimizer.zig#optimizer

```sh
zig build run -- batch     # what small batches say the slope is
zig build run -- race      # three ways down the same valley
zig build run -- average   # noisy slopes, their average, and Adam's step
```

<<< @/code/projects/ai/steps/19-batches-and-adam/src/main.zig#race

The first test has the numbers from above, and the second step too. The last one checks that a round really uses each row once, and that every input still belongs to its answer after shuffling:

<<< @/code/projects/ai/steps/19-batches-and-adam/src/optimizer.zig#test

`optimizer.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/19-batches-and-adam`.

::: code-group
<<< @/code/projects/ai/steps/19-batches-and-adam/src/optimizer.zig [optimizer.zig]
<<< @/code/projects/ai/steps/19-batches-and-adam/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/deeper-networks/19-batches-and-adam) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
