---
title: "Derivatives"
description: "How steep a curve is at a single point, why x² has the slope 2x, the rules for sums, products, e and ln, the chain rule that all learning rests on, and how to check any slope by measuring it."
group: "Maths for AI"
order: 2
step: 02-derivatives
---

# Derivatives

A program learns by turning its numbers a little, so that it makes fewer mistakes. But which way should it turn them, and will it help a lot or hardly at all? That's a question about steepness. A small step to the right: does the graph go up or down there, and how much?

For a [straight line](/ai/maths-for-ai/01-functions-and-graphs#the-straight-line) you know the answer. It's $w$, everywhere. A curve is steeper in one place than in another. So we need the steepness **at a place**, and it has a name: the **derivative**. The part of maths that works with it is called **calculus**. It has a frightening name, but it begins with one division.

## The slope between two points

Take two points of the graph. How far is it up from one to the other, and how far across? Divide:

$$
\text{slope} = \frac{\text{up}}{\text{across}}
$$

For $x^2$, from $x = 1$ to $x = 3$: y goes from 1 to 9. That's 8 up and 2 across, so the slope is 4. But that's the slope of the whole way. Near 1 the curve is flatter, and near 3 it's steeper.

So bring the second point closer. From 1 to 2 it's 3 up and 1 across: 3. From 1 to 1.1 it's 0.21 up and 0.1 across: 2.1.

<play-closer />

```text
x^2 at 1:      h   slope
               2   4.000
               1   3.000
             0.5   2.500
             0.1   2.100
            0.01   2.010
           0.001   2.001
```

The way across is usually called $h$. As it shrinks, the slope settles at 2. The number that something settles at is called its **limit**. You can't simply put in $h = 0$, because then there's nothing up and nothing across, and 0 / 0 has no answer. But you can see where it's going.

## Why it's 2x

Seeing is good, and knowing is better. Do the same with letters, for any x. The first point is at $x$, the second at $x + h$:

$$
\begin{aligned}
\text{up} &= (x + h)^2 - x^2 \\
&= x^2 + 2xh + h^2 - x^2 \\
&= 2xh + h^2 \\
\frac{\text{up}}{\text{across}} &= \frac{2xh + h^2}{h} = 2x + h
\end{aligned}
$$

The division is done, and now $h$ may shrink to nothing. What's left is $2x$. At 1 that's 2, as measured. At 3 it's 6. At 0 it's 0: there, at the bottom of the bowl, the curve is level.

So the slope is itself a **function**: give it a place, and it tells you how steep it is there. If the function is $f$, its derivative is written $f'$, "f prime". People also write $\frac{dy}{dx}$, which looks like up divided by across, with very small steps. Both mean the same.

$$
f(x) = x^2 \quad \Rightarrow \quad f'(x) = 2x
$$

Let a point go along a graph, and draw each slope as a height. That gives you the graph of the derivative:

<play-tangent />

The sign tells you the direction. Above 0, the graph goes up to the right. Below 0, it goes down. **And where the slope is 0, there's the bottom of a valley, or the top of a hill** (or just a level spot on the way). That's how a program can find the lowest point without seeing the whole graph.

## A few rules

Nobody shrinks $h$ anew for each function. You do it once for the simple ones and put the rest together.

| Function | Its slope | Why |
|---|---|---|
| a number, such as 5 | 0 | it never changes |
| $x$ | 1 | 1 more is 1 more |
| $c \times u$ | $c \times u'$ | c times as high is c times as steep |
| $u + v$ | $u' + v'$ | both changes add up |
| $x^2$ | $2x$ | see above |
| $x^n$ | $n x^{n-1}$ | the same sum with more brackets |

For example $\frac{x^3}{4} - 2x$, the second curve the slope figure above offers. $x^3$ has the slope $3x^2$, so the whole has $\frac{3}{4} x^2 - 2$. At $x = 2$ that's $3 - 2 = 1$.

### Products

What if two things are multiplied that both change? It's tempting to multiply their slopes, and it's wrong: $x \times x$ would then have the slope $1 \times 1 = 1$, but it's $2x$.

A product is the area of a rectangle. Let both sides grow a little:

<play-area />

The rectangle gets a strip on the right, $u'h$ wide and $v$ high, and a strip below, $u$ wide and $v'h$ high. The corner is $u'h \times v'h$. It has $h$ in it twice, so when you divide by $h$, one is left, and it shrinks to nothing. This is the **product rule**:

$$
(u \times v)' = u' \times v + u \times v'
$$

In words: one grows while the other holds still, and the other way round.

### e and ln

In the last step, $e^x$ came from [growing by its own size](/ai/maths-for-ai/01-functions-and-graphs#growing-by-its-own-size). So how fast does it grow? As fast as it's large:

$$
(e^x)' = e^x
$$

It's its own slope. Go back to the figure with the touching line, two sections up, and choose $e^x$: the dots, which draw the slope at each place, land on the graph itself. That's why everyone uses e, and not 2 or 10: $2^x$ has a slope of $0.693 \times 2^x$, and you'd have to carry that number, which is $\ln 2$, through every formula.

And $\ln$ is the mirror image of $e^x$, so up and across have changed places. Its slope is that of $e^x$ turned upside down. At $\ln x$, $e$ to that power is $x$, and upside down:

$$
(\ln x)' = \frac{1}{x}
$$

## The chain rule

Now the most important one. A neural network is a long chain: the first layer changes the second, the second changes the third, and at the end there's the mistake. If you turn a number at the front, what happens at the end?

Take it one link at a time. If u moves 2 times as far as x, and y moves 3 times as far as u, then y moves 6 times as far as x. The slopes are **multiplied**:

<play-chain />

$$
\text{slope of y for x} = (\text{slope of y for u}) \times (\text{slope of u for x})
$$

It isn't only true for straight lines. Close enough to a place, every one of our curves looks like a straight line, and that's all a slope is about.

For example $(2x + 1)^2$ at $x = 2$. Call what's in the brackets $u$. It's 5.

- $u = 2x + 1$ has the slope 2.
- $u^2$ has the slope $2u$, which is 10.
- Together: $10 \times 2 = 20$.

If one link in the chain is 0, everything before it is lost: turn what you like, nothing arrives at the end. Remember that. It's a real problem in deep networks, and it'll come up again.

::: tip Try it
What's the slope of $\ln(x^2 + 1)$ at $x = 2$? There are two links. First the one inside, then ln. Check it in the table below.
:::

## Trust, but measure

It's easy to make a mistake with rules. The good thing is that you can check every slope by measuring it, with a small $h$. It's even better to go a step to **both** sides and take the slope between those two points:

$$
f'(x) \approx \frac{f(x + h) - f(x - h)}{2h}
$$

And how small should $h$ be? As small as possible, you'd think. But look at how far off it is for $e^x$ at 1:

```text
e^x at 1:  h   off, one side   off, both sides
       1e-1             1e-1              5e-3
       1e-2             1e-2              5e-5
       1e-3             1e-3              5e-7
       1e-4             1e-4              5e-9
       1e-5             1e-5             6e-11
       1e-6             1e-6             2e-10
       1e-7             1e-7             6e-11
       1e-8             5e-8              7e-9
       1e-9             2e-7              7e-9
       1e-10            3e-6              7e-7
       1e-11            1e-5              1e-5
       1e-12            1e-5              2e-4
       1e-13            5e-3              5e-4
       1e-14            5e-2              9e-3
       1e-15            5e-2              2e-1
```

First it gets better, and then worse again. An `f64` keeps about 16 digits. If two numbers differ only in the last few of them, those few are all you have after subtracting, and then you divide what's left by something tiny. With both sides, $h = 10^{-5}$ is a good choice for an `f64`. An `f32` has only about 7 digits, so there $h$ has to be larger, about 0.01.

Measuring is slow: a network with a million weights would have to run two million times for one round of learning. So you calculate with the rules, and measure to check them.

## In the project

First, measuring:

<<< @/code/projects/ai/steps/02-derivatives/src/derivative.zig#measured

Then the rules. We could work out each formula's slope on paper and type it in. But there's a nicer way: let every number **carry its slope with it**. A `Value` is a number and its slope. Each operation knows its own rule, and uses it on what it's given:

<<< @/code/projects/ai/steps/02-derivatives/src/derivative.zig#value

Look at `exp` and `ln`: the slope that `u` already has is multiplied in. That's the chain rule, and it's there once and for all. Now you write down a formula, and the slope comes out by itself:

<<< @/code/projects/ai/steps/02-derivatives/src/derivative.zig#examples

`paper` is the slope worked out by hand, so there are three ways to compare:

```text
$ zig build run
at x = 2        paper   by rules   measured
x^2            4.0000     4.0000     4.0000
x^3/4 - 2x     1.0000     1.0000     1.0000
e^x            7.3891     7.3891     7.3891
ln x           0.5000     0.5000     0.5000
x^2 e^x       59.1124    59.1124    59.1124
(2x + 1)^2    20.0000    20.0000    20.0000
ln(x^2 + 1)    0.8000     0.8000     0.8000
```

Programs like PyTorch do this too, only from back to front, since a network has very many numbers going in and only one coming out. You'll build that later on this path.

The plotter got one more function, for the straight line through a point:

<<< @/code/projects/ai/steps/02-derivatives/src/main.zig#tangent

```sh
zig build run -- closer    # two points that come together
zig build run -- tangent   # the slope along three graphs, and its own graph
zig build run -- area      # the two strips of the product rule
zig build run -- chain     # x moves u, and u moves y
```

<<< @/code/projects/ai/steps/02-derivatives/src/derivative.zig#test

`derivative.zig` is new in this step, and `plot.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/02-derivatives`.

::: code-group
<<< @/code/projects/ai/steps/02-derivatives/src/derivative.zig [derivative.zig]
<<< @/code/projects/ai/steps/02-derivatives/src/plot.zig [plot.zig]
<<< @/code/projects/ai/steps/02-derivatives/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/02-derivatives) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.

After that, put slopes to work: in [Learning](/projects/neural-network/02-learning), a program walks downhill along them and finds its numbers by itself.
:::
