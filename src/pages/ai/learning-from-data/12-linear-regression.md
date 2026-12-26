---
title: "Linear regression"
description: "A line, or a plane, through data: the exact answer from a few equations, the same one by walking downhill, one point that pulls too hard, and why you scale the inputs."
group: "Learning from data"
order: 1
step: 12-linear-regression
---

# Linear regression

How long will the ride take? It depends on how far you go and how much of it is uphill. You've got 40 rides in a table, with kilometres, metres uphill and minutes. You're looking for a formula that also fits the 41st.

This stage is about simple models that learn from tables. They're simple, but not out of date. For many tables, they're still a very good choice. And you'll see all the troubles here that large networks have as well, only small enough to look at.

## The model

You know it already. It's a [neuron](/projects/neural-network/01-a-neuron):

$$
\text{minutes} = w_1 \times \text{km} + w_2 \times \text{metres uphill} + b
$$

With one input it's a line, with two a tilted plane, and with more you can't draw it any more, but nothing else changes. Finding the best weights is called **linear regression**.

And "best" means: the average squared mistake is as small as possible. You know why [it's squared](/ai/statistics/10-maximum-likelihood#a-line-and-why-the-error-is-squared).

<play-regress />

## The exact answer

You could walk downhill, as in [Learning](/projects/neural-network/02-learning). But here there's something better. The loss is a bowl. At its lowest place, all [slopes](/ai/maths-for-ai/04-many-slopes) are 0. So write down the slopes, set them to 0, and solve.

Take three points: 1, 2 and 2, 3 and 3, 5. For the line $wx + b$, the slope for $w$ is 0 if

$$
\sum (wx + b - y) \, x = 0 \quad \Rightarrow \quad 14w + 6b = 23
$$

The 14 is $1 + 4 + 9$, all $x^2$ added up. The 6 is all $x$, and the 23 is $2 + 6 + 15$. The slope for $b$ is 0 if

$$
\sum (wx + b - y) = 0 \quad \Rightarrow \quad 6w + 3b = 10
$$

Two equations, two unknowns. Take the second one twice away from the first, and $b$ is gone: $2w = 3$, so $w = 1.5$. Then $b = \frac{10 - 9}{3} = \frac{1}{3}$. Done. No rate, no steps.

With two inputs there are three equations, and with 100 there are 101. You always solve them in the same way: take multiples of one equation away from the others, until only one unknown is left in each. It's called **Gaussian elimination**.

```text
minutes = 2.225 x km + 0.0608 x metres uphill + 5.2
off by about 10.2 minutes

 km  uphill  minutes   the model says
 87    1580      291              295
 97     232      219              235
119    1451      360              358
 30    1335      132              153
 52     671      167              162
```

The rides are made up, so you know the truth: 2.2 minutes per kilometre, 0.06 per metre uphill, 8 for getting ready, and chance with a standard deviation of 10. The model comes close to all of it. And it's off by about 10 minutes, as much as the chance. More isn't possible: nobody can predict chance.

So you can also **read** this model. 100 metres uphill cost about 6 minutes, as much as 2.7 kilometres on the flat. With a large network, you can't do that.

### When there's no answer

What if you give it kilometres and miles? Then both columns say the same. You can take something away from one weight and give it to the other, and nothing changes. There are infinitely many best answers. In the equations, a whole row becomes 0, and `solve` returns `null`.

## One point that pulls

The mistake counts squared. So a point that's twice as far away counts four times as much in the loss:

<play-outlier />

A single wrong number, say 3000 minutes instead of 300, can bend the whole line. So look at your data first. And notice **where** it pulls: in the middle, a point only lifts the line. At the edge, it turns it.

## Walking there

If there's an exact answer, why walk downhill at all? Because it's only there for this one kind of model. As soon as a network has a bend in it, there are no such equations. And with a million weights, there would be a million equations with a million numbers each.

So walk, and compare. With these rides, a nasty surprise is waiting:

```text
steps    loss as they are    loss scaled    (the lowest is 104.8)
     1            47251.0         8315.3
    10            15455.3          104.8
   100             5406.0          104.8
  1000              194.1          104.8
100000              108.2          104.8
the bias after that: 0.11
```

After 100,000 steps, the first one still hasn't arrived. Its bias is 0.11 instead of 5.2. The other one was there after 10.

You know why, from [Curvature](/ai/maths-for-ai/05-curvature#how-large-may-a-step-be). It's the long, narrow valley. The metres uphill go up to 2000. A tiny change of their weight changes everything, so the loss bends sharply there, and the rate has to be tiny: 0.0000007. The bias only ever gets multiplied by 1, and at this rate it hardly moves.

<play-scale />

### Scaling

The cure is simple. For each input, take its mean away, and divide by its standard deviation:

$$
x_{\text{new}} = \frac{x - \text{mean}}{\text{deviation}}
$$

Now each input has the mean 0 and the standard deviation 1. The valley becomes nearly round, and one rate suits all. The predictions stay the same, since the weights change along with the inputs.

Nearly everything that walks downhill needs this. That's why pictures are scaled before a network sees them. And large networks do it again between their layers, which is called **normalising**.

There's one trap. Take the mean and the deviation from the data you **learn** from, and use these same two numbers for each new ride. If you worked them out anew for a single ride, its deviation would be 0.

::: tip Try it
Find the line through 0, 1 and 1, 3 and 2, 4 with two equations. Then check: do the three mistakes add up to 0? Why must they?
:::

## In the project

The model has as many weights as you tell it, and the compiler makes a version for each number:

<<< @/code/projects/ai/steps/12-linear-regression/src/regression.zig#model

For the exact answer, the bias becomes a weight whose input is always 1. Then all equations look alike:

<<< @/code/projects/ai/steps/12-linear-regression/src/regression.zig#exact

<<< @/code/projects/ai/steps/12-linear-regression/src/regression.zig#solve

And scaling:

<<< @/code/projects/ai/steps/12-linear-regression/src/regression.zig#scale

```sh
zig build run -- fit       # a line walks into a cloud of points
zig build run -- outlier   # one point wanders and pulls the line along
zig build run -- valley    # the map of the loss, as it is and scaled
```

<<< @/code/projects/ai/steps/12-linear-regression/src/main.zig#fit

The third test is the one that counts: both ways have to end at the same weights.

<<< @/code/projects/ai/steps/12-linear-regression/src/regression.zig#test

`regression.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/12-linear-regression`.

::: code-group
<<< @/code/projects/ai/steps/12-linear-regression/src/regression.zig [regression.zig]
<<< @/code/projects/ai/steps/12-linear-regression/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/learning-from-data/12-linear-regression) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
