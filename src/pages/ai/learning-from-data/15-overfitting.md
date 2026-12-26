---
title: "Overfitting"
description: "How a model learns the noise along with the pattern, how you see it, bias against variance, and three cures: a simpler model, more data, and holding the weights down."
group: "Learning from data"
order: 4
step: 15-overfitting
---

# Overfitting

In [Train, validate, test](/ai/learning-from-data/14-train-validate-test), one neighbour was right about everything it knew, and worse on everything else. That wasn't a special case. It happens to every model that has enough freedom, up to the largest networks. On this page you'll see how it comes about, and what helps.

## Curves with more and more bends

A line has two numbers, $w x + b$. Add an $x^2$, and it's a parabola. Add an $x^3$, and it can bend twice. Each further **power** allows one more bend. For the model, these are just more columns in the table: $x$, $x^2$, $x^3$ and so on. So it's still [linear regression](/ai/learning-from-data/12-linear-regression), with an exact answer.

Here are 20 points. Behind them is a smooth curve, and chance has moved each point up or down a little:

<play-overfit />

```text
power   loss on 20 it learned   loss on 500 others   weights squared
    1                   0.539                0.506                 0
    2                   0.483                0.565                 1
    3                   0.065                0.134                30
    4                   0.059                0.143                35
    5                   0.034                0.110               129
    6                   0.034                0.113               123
    8                   0.033                0.113               239
   10                   0.024                0.161             94178
   12                   0.018                5.271           3903008
   15                   0.012               61.041          11901531
```

Look at the second column. It only ever falls. Of course: whoever may use $x^{15}$ can also leave it out, so more freedom never makes it worse.

The third column falls too, and then it turns. The best one is power 5, with 0.110. It can't get much better than that, because chance alone makes up 0.09. At power 15, the loss is 61. The curve goes through nearly every point, and in between it shoots off.

- Too few bends: the model is bad on both. It **underfits**.
- Too many bends: it's great on what it learned and bad on everything else. It **overfits**. It has learned the chance by heart, as if it meant something.

So watch **both** numbers while a model learns. If they drift apart, it's overfitting. The first number alone will never tell you.

## Two ways to be wrong

Why is the loss on others high? There are two reasons, and you can see them apart if you learn again and again, from 20 new points each time:

<play-redraw-curve />

- With power 1, all lines look alike. But even their average is far from the truth. A line can't bend. This part is called **bias**. (It has nothing to do with the bias $b$ of a neuron.)
- With high powers, the average is close to the truth. But each single curve is somewhere else, depending on the chance in its points. This part is called **variance**, as in [Random samples](/ai/statistics/08-random-samples).

And both add up, exactly, to how far off you are on average:

```text
power   bias²   variance   together
    1   0.341      0.008      0.349
    3   0.025      0.014      0.040
    5   0.000      0.022      0.022
    7   0.000      0.030      0.030
    9   0.000      0.039      0.039
```

Less of the one usually means more of the other. The best model lies in between. On top comes the chance in the new points themselves, and nobody can do anything about that.

## Cure 1: more data

The easiest one to understand, and often the most expensive one to get:

<play-losses />

```text
points   power 1   power 15   (loss on the 500 others)
    20     0.509      0.526
    50     0.508      0.141
   200     0.505      0.091
  1000     0.505      0.090
 10000     0.505      0.089
```

With 200 points, power 15 is just as good as it gets. There's too much there to learn it by heart, so what's left is the pattern. It doesn't need fewer bends at all any more.

But data doesn't help against bias. The line stays at 0.505, even with 10,000 points. That's how you find out what's missing: if both losses are high, take a larger model. If only the second is high, get more data, or use one of the other cures.

(In the first table, power 15 had a loss of 61 with 20 points, and here it's 0.526. That's not a mistake. They're 20 other points. That's variance.)

## Cure 2: hold the weights down

Look at the last column of the first table: all weights squared and added up. At power 5 it's 129, and at power 15 it's nearly 12 million. For a curve to shoot up and down between two points, its weights must be huge, and nearly cancel each other out.

So make large weights expensive. Don't just look for the smallest loss, but for the smallest

$$
\text{loss} + \lambda \sum w^2
$$

$\lambda$ (lambda) says how much a weight costs. The bias isn't counted, as it only moves the curve up and down.

<play-hold />

```text
  hold   loss on 20 it learned   loss on 500 others   weights squared
     0                   0.012               61.041        11901530.8
0.000001                 0.024                0.441            1319.2
0.0001                   0.032                0.117              79.9
 0.001                   0.048                0.124              27.5
  0.01                   0.117                0.191               7.7
   0.1                   0.312                0.338               0.9
     1                   0.513                0.502               0.0
```

With 0.0001, power 15 reaches 0.117. That's nearly as good as power 5, without anybody having to choose the right power. With 1, hardly anything is left of the curve but a flat line. So $\lambda$ is a dial between variance and bias. You turn it with the second part of your data, never with the first.

If you walk downhill instead, the slope of $\lambda w^2$ is $2 \lambda w$. So with each step, every weight loses a small part of itself. That's why it's called **weight decay** in networks, and nearly every large model is trained with it. You can also read it with [Bayes' rule](/ai/statistics/09-bayes-rule): it's a belief you had before you saw any data, and it says "large weights are unlikely".

## Cure 3: a simpler model, or stopping early

Power 5 instead of 15 is a cure too. For networks, that means fewer neurons.

And there's one that costs nothing. If you walk downhill, the weights start small and grow. So watch the loss on the second part, and stop when it turns up. It's called **early stopping**.

::: tip Try it
In the first figure, find the power that's best on the 300 others. Then hide the truth, and try to find it just by looking at the curve. What do you go by?
:::

## In the project

A curve is its weights. Its size is what gets held down:

<<< @/code/projects/ai/steps/15-overfitting/src/curve.zig#curve

`fit` uses `solve` from linear regression. Holding down takes just one line: $\lambda$ gets added to the diagonal. That also helps the calculation. The equations for high powers are so close to each other that an `f64` runs out of digits, so a tiny bit is always there:

<<< @/code/projects/ai/steps/15-overfitting/src/curve.zig#fit

And bias and variance, by learning 300 times:

<<< @/code/projects/ai/steps/15-overfitting/src/curve.zig#parts

```sh
zig build run -- bends   # more and more bends through the same points
zig build run -- again   # new points each time: a line, and wilder curves
zig build run -- hold    # power 15, held down and let go
zig build run -- more    # power 15, with more and more points
```

<<< @/code/projects/ai/steps/15-overfitting/src/main.zig#bends-mode

<<< @/code/projects/ai/steps/15-overfitting/src/curve.zig#test

`curve.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/15-overfitting`.

::: code-group
<<< @/code/projects/ai/steps/15-overfitting/src/curve.zig [curve.zig]
<<< @/code/projects/ai/steps/15-overfitting/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/learning-from-data/15-overfitting) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
