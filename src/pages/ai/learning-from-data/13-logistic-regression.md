---
title: "Logistic regression"
description: "One neuron that answers yes or no: from a sum to a probability, the border it draws, why its slope is so simple, and why the squared mistake gets stuck."
group: "Learning from data"
order: 2
step: 13-logistic-regression
---

# Logistic regression

Is this rider a sprinter or a climber? Is this mail spam? Does this person finish the race? Many questions don't ask for a number. They ask for yes or no.

You could write 1 for yes and 0 for no, and draw a [line](/ai/learning-from-data/12-linear-regression) through that. But a line doesn't stop. Somewhere it says 1.7 or −0.4, and that's no answer.

## From a sum to a probability

You already have the right tool. In [Bayes' rule](/ai/statistics/09-bayes-rule#evidence-adds-up), the weights of all the evidence added up to one number: above 0 for yes, below 0 for no. At the end, this turned it into a probability:

$$
\sigma(z) = \frac{1}{1 + e^{-z}}
$$

It's called the **sigmoid**, because it looks a bit like an S. At 0 it's exactly a half. Far to the right it comes closer and closer to 1, and far to the left to 0, but never quite gets there.

So take a neuron, and put the sigmoid behind it:

$$
p = \sigma(w_1 x_1 + w_2 x_2 + b)
$$

That's **logistic regression**. In spite of its name, it doesn't predict numbers. The filter for mails *counted* its weights. This one **learns** them, all at the same time. So if two words always come together, it can give each of them half, and that's just what naive Bayes couldn't do.

<play-sigmoid />

## What it costs, and which way is down

You know the loss, from [Maximum likelihood](/ai/statistics/10-maximum-likelihood#an-answer-out-of-several): minus the logarithm of the probability that the model gave to what's true. If it's a yes, that's $-\ln p$. If it's a no, $-\ln(1 - p)$.

Now you need the slope for a weight. With the [chain rule](/ai/maths-for-ai/02-derivatives), it goes through three functions: the logarithm, the sigmoid, and the sum. That looks like a lot of work. But nearly everything cancels, and what's left is this:

$$
\frac{\partial \text{loss}}{\partial w} = (p - y) \times x
$$

$y$ is the truth, 1 or 0. So: how far you're off, times the input. It's the same as with a line, except for the 2. That's no coincidence. The logarithm undoes the $e$ that's in the sigmoid.

There are no equations for an exact answer here, because $p$ bends. But the loss is a bowl with one lowest place, so you walk downhill and can't get lost.

## The border

With two inputs, you can look at it from above. 200 riders, how heavy they are, and how many watts they reach in a sprint:

<play-border />

Where the sum is 0, the model says 50%. That's the **border**, and it's always a straight line. The weights are an arrow that stands at right angles to it. Its direction says what makes a sprinter. Its **length** says how sudden the border is: with long weights, the model is sure of everything, and with short ones, there's a wide band of "perhaps".

```text
steps    loss    right
    0   0.693    52.5%
    1   0.587    90.5%
   10   0.329    91.0%
  100   0.242    90.5%
 1000   0.240    90.5%
weights: 1.93 for kg, 2.58 for watts, bias -0.32

  kg   watts    a sprinter?
  60     900           0.2%
  70    1150          43.1%
  75    1150          74.6%
  70    1300          83.0%
  85    1500         100.0%
```

Before the first step, the loss is 0.693. That's $\ln 2$, the cost of tossing a coin. Remember this number: if a network has to choose between two answers and begins far away from it, look for a mistake.

And look at the two columns. After one single step, 90.5% are right, and it doesn't get better after that. But the loss goes on falling for a long time. The border was soon in place, but the model wasn't sure enough yet. The share of right answers only sees which side you're on. The loss also sees **how sure** you are.

It can't get to 100%, because the two groups overlap. A light sprinter looks just like a heavy climber.

Which weight is larger? Watts, with 2.58 against 1.93. You may only compare them because the inputs are scaled. One standard deviation more in watts multiplies the odds by $e^{2.58} \approx 13$.

## Sure, and wrong

Why not take the squared mistake again, $(p - y)^2$? It's 0 if you're right, and larger the further you're off. Try it with a model that's quite sure of a no, while the answer is yes:

<play-stuck />

```text
it's a yes, and   the chance   slope of the     slope of
the score is      is           squared mistake  minus ln
   -8             0.00034         -0.00067       -0.99966
   -4             0.01799         -0.03469       -0.98201
   -2             0.11920         -0.18496       -0.88080
    0             0.50000         -0.25000       -0.50000
    2             0.88080         -0.02503       -0.11920
    4             0.98201         -0.00064       -0.01799
```

At −8, the model couldn't be more wrong. But the squared mistake has nearly no slope there. The sigmoid is flat out there, and with the chain rule, its tiny slope gets multiplied into everything. So the model doesn't move, precisely where it has the most to learn.

With minus the logarithm, the slope is nearly −1: full speed. This isn't just a detail. Layers whose slopes get tiny kept large networks from learning for years. It's called the **vanishing gradient**, and you'll meet it again.

::: tip Try it
A model has the weight 2 and the bias −6. For which input does it say 50%? What does it say one step to the right of that? And if you double both numbers, what stays the same, and what changes?
:::

## In the project

The sigmoid is one line. The cost needs some care: at a score of −1000, $p$ is exactly 0 in an `f64`, and its logarithm is minus infinity. So `cost` works with the score itself, and never with $p$:

<<< @/code/projects/ai/steps/13-logistic-regression/src/logistic.zig#sigmoid

The model is nearly the same as for the line. Only `slopes` has the sigmoid in it:

<<< @/code/projects/ai/steps/13-logistic-regression/src/logistic.zig#model

```sh
zig build run -- curve    # one input: where does no turn into yes?
zig build run -- border   # two inputs: a border between sprinters and climbers
zig build run -- stuck    # sure and wrong, with both losses
```

<<< @/code/projects/ai/steps/13-logistic-regression/src/main.zig#border

The third test compares the slopes with measured ones. If you work out a slope on paper, always do this:

<<< @/code/projects/ai/steps/13-logistic-regression/src/logistic.zig#test

`logistic.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/13-logistic-regression`.

::: code-group
<<< @/code/projects/ai/steps/13-logistic-regression/src/logistic.zig [logistic.zig]
<<< @/code/projects/ai/steps/13-logistic-regression/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/learning-from-data/13-logistic-regression) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
