---
title: "Maximum likelihood"
description: "Choose the numbers that make what you've seen most probable: for a coin, a bell curve and a line, and why the squared error and the loss of a network both come from this one idea."
group: "Statistics"
order: 3
step: 10-maximum-likelihood
---

# Maximum likelihood

Networks learn by making a loss as small as possible. For [numbers](/projects/neural-network/02-learning), it was the mistake squared. For [answers](/projects/neural-network/05-probability), it was the logarithm of a probability. Why these two? Why not the mistake to the power of four?

Both come from the same idea. It's one of the most important ones on this path: **choose the numbers that make what you've seen most probable**.

## A coin

You throw a coin 10 times, and it shows heads 7 times. Is it fair? Suppose heads has the chance $p$. Then exactly this row of throws has the probability

$$
p^7 \times (1 - p)^3
$$

since the throws don't depend on each other, and so you multiply. Now try it for different $p$:

```text
7 heads, 3 tails   how probable        its ln
if heads has 0.3        0.000075        -9.498
if heads has 0.5        0.000977        -6.931
if heads has 0.6        0.001792        -6.325
if heads has 0.7        0.002224        -6.109
if heads has 0.8        0.001678        -6.390
if heads has 0.9        0.000478        -7.645
```

All of these are small: any one row of ten throws is unlikely. What counts is where it's **largest**. That's at 0.7, the share of heads. It's just what you'd have guessed.

<play-coin />

How probable the data is, seen as a function of the numbers you're looking for, is called the **likelihood**. Choosing the numbers where it's largest is **maximum likelihood**.

Mind the difference: the curve doesn't say how likely each $p$ is. For that you'd need to know what you believed before, as in [Bayes' rule](/ai/statistics/09-bayes-rule). It only says how well each one fits.

But you see something else in it. With 10 throws, the hill is wide: a fair coin still has 44% of the height at the top. With more throws, it gets narrower and narrower, and you're surer.

### Logarithms again

Why is there an "ln" in the table? With 2000 throws, you multiply 2000 numbers below 1:

```text
1400 of 2000        multiplied    ln added up
if heads has 0.5                0        -1386.3
if heads has 0.7                0        -1221.7
if heads has 0.9                0        -1529.1
```

The product is so small that an `f64` can only hold 0. Then all chances look equally good. The logarithm turns multiplying into adding, and there's no problem. It also always grows when the number itself grows. So its highest point is at the **same place**.

### Too sure

Three throws, three times heads. The best $p$ is $\frac{3}{3} = 1$: this coin always shows heads! That's what the data says, but nobody would believe it. Maximum likelihood knows nothing but the data. With little of it, it's **too sure**. That's exactly what was wrong with *money* in the spam filter, and so counting everything once more helps here as well: $\frac{3 + 1}{3 + 2} = 0.8$.

Keep that in mind. Networks have the same trouble, and it's called **overfitting**.

## A bell curve

Now twelve mornings in March, in degrees: −0.5, 1.2, 0.3, and so on. You think they come from a bell curve. Which one?

For each morning, the bell has a height there, its density. Multiply all twelve, or add up their logarithms. Then shift the bell and change its width, until the sum is as large as possible:

<play-fit />

If the bell is too far to the left, the mornings on the right get almost nothing. If it's too wide, all of them get little. And if it's too narrow, those at the edge get nearly 0, and the logarithm of nearly 0 is very far below 0.

You could walk there, with slopes for both numbers. Only this time it's uphill:

```text
mornings: mean 0.867, deviation 1.054, ln -17.656
step  0: mean -3.000, deviation 3.000, ln -34.918
step 20: mean -0.785, deviation 2.716, ln -26.138
step 40: mean  0.813, deviation 1.062, ln -17.672
step 60: mean  0.867, deviation 1.054, ln -17.656
step 80: mean  0.867, deviation 1.054, ln -17.656
```

The first line comes from a formula. Set both slopes to 0, and what you get is old friends: the best middle is the **mean**, and the best width is the **standard deviation**. So the mean isn't just a habit. It's the middle that makes the data most probable, if the data is bell-shaped.

A small thing: here you divide by $n$, and in [Tables](/projects/neural-network/07-tables#the-mathematics-describing-numbers) by $n - 1$. Maximum likelihood measures the distances from the mean of these same twelve numbers, and they're a bit closer to that than to the true one. So it comes out a little too small. With many numbers, you don't notice.

## A line, and why the error is squared

Now eight rides: how many hundreds of metres uphill, and how many hours they took. You're looking for the line $wx + b$. No line goes through all points. So assume: each ride lies on the line, plus some chance that comes from a **bell curve**.

So at each point, there's a bell on the line. The further a point is from it, the less probable it is:

<play-squares />

What's the logarithm of how probable a point is? Look at the bell. It's $e^{-\text{away}^2 / 2}$ times a fixed number. The logarithm and the $e$ undo each other, and what's left is

$$
-\frac{\text{away}^2}{2} - \text{a fixed number}
$$

For all points together, you add them up. So the ln is largest where the sum of the **squared distances** is smallest. That's the whole reason for the square:

```text
line               squares    ln, with deviation 1
0.0 x + 3            15.92           -15.312
1.0 x + 0             9.12           -11.912
0.5 x + 1             2.52            -8.612
0.6 x + 1             1.04            -7.872
```

Look at the first two lines. There are 6.8 less in squares, and 3.4 more in ln: always half.

So **squared error means: I believe in bell-shaped chance**. If that isn't true, it's the wrong loss. One huge mistake counts enormously when squared, because a bell curve almost never does that. If your data has such outliers, there are better choices, such as the distance without a square.

## An answer out of several

A network that sorts pictures says: 70% cat, 20% dog, 10% bird. The picture shows a cat. How probable did the network think the right answer? 0.7. And for all pictures together, you multiply again, or add up logarithms:

$$
\ln p_1 + \ln p_2 + \dots + \ln p_n
$$

You want that to be as large as possible. Put a minus in front and divide by $n$, and it should be as small as possible. That's the average of $-\ln p$: precisely the loss from [Probability](/projects/neural-network/05-probability#what-a-guess-costs). It's called **cross-entropy**.

So now you know where both come from. And you can make losses of your own: say which chance is at work, write down its logarithm, and put a minus in front.

::: tip Try it
A coin shows heads 2 times in 8 throws. What's the best $p$? And how much more probable are these throws with it than with a fair coin?
:::

## In the project

For the coin, two functions are enough:

<<< @/code/projects/ai/steps/10-maximum-likelihood/src/likelihood.zig#coin

The bell can tell how probable its numbers are, find the best one by formula, and walk uphill:

<<< @/code/projects/ai/steps/10-maximum-likelihood/src/likelihood.zig#bell

And the line has both views, squares and logarithms:

<<< @/code/projects/ai/steps/10-maximum-likelihood/src/likelihood.zig#line

```sh
zig build run -- coin   # more and more throws, and a hill that gets narrower
zig build run -- bell   # a bell walks uphill from three starts
zig build run -- line   # a line turns through the rides
```

<<< @/code/projects/ai/steps/10-maximum-likelihood/src/main.zig#bell-mode

How do you test that something is the best? You try what's next to it. None of the neighbours may be better:

<<< @/code/projects/ai/steps/10-maximum-likelihood/src/likelihood.zig#test

`likelihood.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/10-maximum-likelihood`.

::: code-group
<<< @/code/projects/ai/steps/10-maximum-likelihood/src/likelihood.zig [likelihood.zig]
<<< @/code/projects/ai/steps/10-maximum-likelihood/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/statistics/10-maximum-likelihood) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
