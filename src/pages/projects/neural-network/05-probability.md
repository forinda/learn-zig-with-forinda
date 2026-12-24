---
title: "Probability"
description: "Scores turned into probabilities with softmax, exponentials and logarithms from scratch, why the loss is a logarithm, and keeping e to the power of 100 out of an f32."
group: "A neural network"
order: 5
step: 05-probability
---

# Probability

A network that chooses between answers ends with a layer that has one neuron for each: one for "verb", one for "noun",
and so on. Its sums are **scores**, and scores can be anything: 2, 1, -1. Two things are missing. How sure is the
network? And how wrong was it?

## From scores to probabilities

Probabilities have two rules: none is below 0, and together they make 1. **Softmax** turns any scores into numbers
that follow both:

```text
pᵢ = e^zᵢ / (e^z₁ + e^z₂ + … + e^zₙ)
```

`e` is a number, about 2.718, and `e^z` is `e` multiplied by itself `z` times (and, for the numbers between,
the smooth curve through those). It has what's needed here:

- it's **always above 0**, even for a negative `z`: `e^-1` is 1 / `e`, about 0.368;
- it **keeps the order**: a bigger score gives a bigger number;
- adding 1 to a score always multiplies the result by the same amount, `e`.

Dividing by the total then makes them add up to 1. For the scores 2, 1 and -1:

```text
e^2 = 7.389    e^1 = 2.718    e^-1 = 0.368        total 10.475

7.389 / 10.475 = 0.705      2.718 / 10.475 = 0.259      0.368 / 10.475 = 0.035
```

<<< @/code/projects/neuro/steps/05-probability/src/probability.zig#softmax

### e to the power of 100

The first line of that function isn't in the formula. An `f32` holds numbers up to about 3.4 × 10³⁸, and `e^100` is
about 2.7 × 10⁴³: `@exp` returns `inf`, and `inf / inf` is `nan`. One large score would ruin every weight in the
network.

Subtracting the largest score from all of them fixes it, without changing the answer. Take any number `t` from every
score: `e^(z - t)` is `e^z / e^t`, so the top and the bottom of the fraction are both divided by `e^t`, and it cancels. Now
the largest is always `e^0` = 1, and nothing overflows. The mathematics and the program compute the same thing, and
only one of them works.

## The mathematics: logarithms

The loss needs one more function. The **logarithm** undoes `e^z`: `ln(x)` is the power you'd have to raise `e` to, to
get `x`. So `ln(1)` = 0, because `e^0` = 1, and `ln(7.389)` = 2.

Its most useful property comes from how powers multiply. `e^a × e^b = e^(a + b)`, so

```text
ln(x × y) = ln(x) + ln(y)
```

**Logarithms turn multiplying into adding.** Here's why that matters. Suppose the network sees four words and gives
the right answers the probabilities 0.9, 0.5, 0.8 and 0.1. The probability it gave to getting all of them right is
their product, 0.036, and the best network is the one that makes it as large as possible. That's called **maximum
likelihood**. But for 10,000 words, the product is so small that an `f32` holds 0. Its logarithm is a sum, and a sum of
10,000 ordinary numbers is no trouble.

For probabilities, which are at most 1, the logarithm is 0 or negative. A loss should be larger when things are worse,
so flip the sign:

```text
loss = -ln(probability given to the right answer)
```

<<< @/code/projects/neuro/steps/05-probability/src/probability.zig#loss

This is **cross-entropy**, the loss behind nearly every network that chooses, language models included. See how it
grows:

| Probability given to the right answer | Loss |
|---|---|
| 1 | 0 |
| 0.9 | 0.105 |
| 0.5 | 0.693 |
| 0.1 | 2.303 |
| 0.01 | 4.605 |

Being right and unsure costs a little. Being sure and wrong costs a lot. That's what makes a network that learns this
way admit when it doesn't know.

## What a guess costs

A network that knows nothing gives each of `n` answers the probability `1/n`. Its loss is

```text
-ln(1/n) = ln(n)          2 answers: 0.693     7 answers: 1.946     24 answers: 3.178
```

Remember this one. A new network should start near `ln(n)`. If it starts far above, its weights are too large, or
there's a bug. If its loss *stays* there, it isn't learning.

::: tip Try it
Add 10 to all three scores in `main`. Predict the new table before you run it.
:::

## In the project

The table for the three scores, with the loss there would be if each answer were the right one:

<<< @/code/projects/neuro/steps/05-probability/src/main.zig#table

```text
$ zig build run
answer       score  probability  loss if right
verb           2.0        0.705          0.349
noun           1.0        0.259          1.349
determiner    -1.0        0.035          3.349
```

Look at the last column: 0.349, 1.349, 3.349. The gaps are the gaps between the scores. The logarithm undid the
exponential, and that will make the next step's hardest formula come out short.

<<< @/code/projects/neuro/steps/05-probability/src/probability.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/05-probability/src/probability.zig [probability.zig]
<<< @/code/projects/neuro/steps/05-probability/src/layer.zig [layer.zig]
<<< @/code/projects/neuro/steps/05-probability/src/matrix.zig [matrix.zig]
<<< @/code/projects/neuro/steps/05-probability/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/05-probability/build.zig [build.zig]
<<< @/code/projects/neuro/steps/05-probability/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/05-probability) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
