---
title: "Integrals"
description: "The area under a curve from thin strips, why its slope is the curve itself, and how an area says how likely something is."
group: "Maths for AI"
order: 7
step: 07-integrals
---

# Integrals

Your bike computer shows how fast you're going, second by second. How far have you come? If you always go at 5 metres per second, it's easy: after 60 seconds it's 300 metres. But if the speed changes all the time?

Then go through it second by second. During one second, the speed hardly changes. So multiply it by one second, and add everything up. That's all an integral is: **adding up many small pieces**.

In a graph, each piece is a strip. It's as wide as one second and as high as the speed. All of them together are the **area under the curve**.

## Strips

How large is the area under $x^2$ from 0 to 3? Cut it into three strips, each 1 wide. How high do you make them? Take the height in the middle of each one, at 0.5, 1.5 and 2.5:

$$
0.25 + 2.25 + 6.25 = 8.75
$$

The true area is 9. That's quite close, for three strips. Now cut them thinner:

<play-strips />

```text
x^2 from 0 to 3   left edge     middle
   3 strips        5.00000    8.75000
   6 strips        6.87500    8.93750
  12 strips        7.90625    8.98438
  24 strips        8.44531    8.99609
1000 strips        8.98650    9.00000
```

The height at the left edge is always too small here, since the curve goes up. The middle is too high on one side and too low on the other, and that nearly evens out. With twice as many strips, the left edge is **half** as wrong, and the middle only a **quarter** as wrong. That's the same work for a much better result.

Mathematicians write it like this:

$$
\int_0^3 x^2 \, dx = 9
$$

Read it as a loop. The stretched S stands for "sum", from 0 to 3. $x^2$ is the height of a strip, and $dx$ its tiny width. Where the curve is below 0, the strips count as **less than nothing**. Riding backwards brings you back.

## Undoing a derivative

Where does the exact 9 come from? Let the right edge wander, and write down the area so far for each place. That's a function too:

<play-gather />

How fast does the area grow? Go a tiny bit $h$ further, and one more strip is added. It's $h$ wide and as high as the curve is there. So the area grows by $f(x) \times h$, and its slope is

$$
\frac{f(x) \times h}{h} = f(x)
$$

**The slope of the area is the height of the curve.** So the integral undoes the derivative. It's the same for the ride: the slope of the way is the speed, and the area under the speed is the way.

So you can find areas without strips. Look for a function whose slope is $f$. For $x^2$, that's $\frac{x^3}{3}$, because its slope is $\frac{3x^2}{3}$. From 0 to 3 it grows by $\frac{27}{3} = 9$. And the slope of sine is cosine, so the area under cosine must be sine:

```text
   x   area under cos so far     sin x
0.50                  0.47943   0.47943
1.00                  0.84147   0.84147
1.57                  1.00000   1.00000
2.00                  0.90930   0.90930
3.00                  0.14112   0.14112
```

Only this way isn't always open. For the most important curve in this step, there's no such formula out of the functions you know. For that one, you need the strips.

## Chance as an area

In [Probability](/projects/neural-network/05-probability), each answer had a number: 0.7 for a dog, 0.3 for a cat. All together were 1. But how likely is it that somebody is **exactly** 175 cm tall? Not 175.1, not 175.0001. There are infinitely many numbers, and for each single one it's 0.

You can only ask for a range: how likely is it between 170 and 180? For that you draw a curve that is high where the numbers lie close together. It's called a **density**. And the chance for a range is the **area** under the curve there. So all of it together has the area 1.

The best known is the bell curve, the **normal distribution**. When many small things add up by chance, something like it comes out:

$$
p(x) = \frac{1}{\sqrt{2\pi}} \, e^{-x^2 / 2}
$$

The $e^{-x^2/2}$ makes the bell. The number in front only makes sure that the area is 1.

<play-bell />

A program can check that. It adds up strips, and beside it, it lets chance draw a million numbers and counts them:

```text
between         area    of a million
-1 and 1    68.269%          682343
-2 and 2    95.450%          954425
-3 and 3    99.730%          997308
```

So about two thirds lie within 1 of the middle, 95% within 2, and nearly all within 3. It's worth knowing these three by heart.

In a density, a height isn't a chance yet. If the bell is only 0.1 wide, it's 3.99 high. No chance can be more than 1, but a density can, as long as the area stays 1.

## What it's for

- The weights of a network begin with random numbers from a bell curve, and how wide it is decides whether it learns at all.
- An **average** over infinitely many possibilities is an integral: each value times its density, all added up. When people say that a network should have a small loss "on average over all pictures", that's what they mean.
- Nobody can work out that integral for all pictures. So you take a handful by chance and use their average instead. That's exactly what learning with batches does.

You've now got the maths that this path needs to begin with: functions, slopes, matrices, many slopes at once, bends, special directions and areas. Next come chance and data.

::: tip Try it
A ride begins at 0 and gets faster by 2 metres per second each second. How fast is it after 5 seconds, and how far has it come? Draw the speed and look for the area, without any formula.
:::

## In the project

An integral is one loop. `area` takes the height in the middle, `byLeftEdge` the one at the edge, to compare:

<<< @/code/projects/ai/steps/07-integrals/src/integral.zig#area

The bell curve and the chance for a range:

<<< @/code/projects/ai/steps/07-integrals/src/integral.zig#bell

And the comparison with a million numbers by chance. `floatNorm` draws from the same bell curve:

<<< @/code/projects/ai/steps/07-integrals/src/main.zig#chance

```sh
zig build run -- strips   # 1, 2, 4, 8, 16 and 48 strips
zig build run -- area     # the area under cosine draws a sine
zig build run -- bell     # from the middle outwards, with rests at 1, 2 and 3
```

<<< @/code/projects/ai/steps/07-integrals/src/main.zig#area-mode

The third test is the most important one. It takes the slope of the area, and compares it with the curve:

<<< @/code/projects/ai/steps/07-integrals/src/integral.zig#test

`integral.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/07-integrals`.

::: code-group
<<< @/code/projects/ai/steps/07-integrals/src/integral.zig [integral.zig]
<<< @/code/projects/ai/steps/07-integrals/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/07-integrals) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
