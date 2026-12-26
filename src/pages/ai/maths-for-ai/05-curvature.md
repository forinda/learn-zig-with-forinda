---
title: "Curvature"
description: "The slope of the slope, a parabola that stands in for any curve, how a computer works out e to the power of x, and how large a step downhill may be before it flies away."
group: "Maths for AI"
order: 5
step: 05-curvature
---

# Curvature

You're walking downhill, always along the [slope](/ai/maths-for-ai/04-many-slopes#downhill). How large may a step be? The slope at your feet only tells you which way to go. Whether the ground soon levels out, or falls away even more steeply, it doesn't tell you. For that you need to know how the slope itself changes. You need to know how the curve **bends**.

## The slope of the slope

The slope of a function is a function too. So it has a slope of its own. That's the **second derivative**, written $f''$:

$$
f(x) = x^2 \qquad f'(x) = 2x \qquad f''(x) = 2
$$

The slope of $x^2$ grows by 2 for each step to the right, everywhere. For $x^3$ it's $f'(x) = 3x^2$ and $f''(x) = 6x$, so the further right, the more it bends.

You know this from driving. The place changes, that's your speed. The speed changes, that's what presses you into the seat.

The sign says which way it bends:

- **Above 0**, the curve bends upwards, like a bowl. If the slope is 0 there, you're at the bottom.
- **Below 0**, it bends downwards, like a hill. If the slope is 0 there, you're at the top.

The bigger the number, the tighter the bend. We'll call it the **bend** here. The word in books is **curvature**, and strictly speaking, they mean a slightly different number by it.

## A parabola that fits

If you know the height and the slope at a place, you can guess the curve nearby with a straight line. If you know the bend as well, you can do better, with a parabola:

$$
f(x + h) \approx f(x) + f'(x) \, h + \frac{f''(x)}{2} \, h^2
$$

Where does the 2 come from? The parabola should bend just as much as the curve. But $h^2$ on its own already has the bend 2, as you saw above. So you take half of it.

<play-touch />

Let's do it for $e^x$ near 0. There the height is 1, the slope 1 and the bend 1, since $e^x$ is its own slope and so also its own bend. For $h = 0.1$ that's $1 + 0.1 + 0.005 = 1.105$. The real value is 1.10517.

```text
e^x near 0      real       line   parabola
         1  2.718282   2.000000   2.500000
       0.5  1.648721   1.500000   1.625000
       0.1  1.105171   1.100000   1.105000
      0.01  1.010050   1.010000   1.010050
```

Go half as far, and the line is only a **quarter** as wrong, the parabola only an **eighth**. So close by, both are very good, and that's why slopes work at all. Far away they're worth nothing.

## More and more parts

Why stop at the bend? The bend has a slope as well, and so on. Take them all along, and you have a **Taylor series**. For $e^x$ at 0, all of them are 1, and it looks like this:

$$
e^x = 1 + x + \frac{x^2}{2} + \frac{x^3}{2 \times 3} + \frac{x^4}{2 \times 3 \times 4} + \dots
$$

Each part is the last one, times $x$, divided by the next number. Nothing but plus, times and divided by. A computer can't do anything else, after all. So this is how it can work out $e^x$:

<play-series />

```text
parts   e^1 from its series
    1   1.000000000000
    2   2.000000000000
    3   2.500000000000
    4   2.666666666667
    5   2.708333333333
    8   2.718253968254
   12   2.718281826198
   18   2.718281828459
```

With 18 parts, twelve digits are right. In [Functions and graphs](/ai/maths-for-ai/01-functions-and-graphs#growing-by-its-own-size), a million parts of growing gave us only five. The real `@exp` first makes $x$ small and then needs only a few parts, but the idea is the same.

## How large may a step be?

Now back to the hillside. Near its lowest point, every smooth bowl looks like a parabola. So look at the simplest one, with the bend $a$:

$$
f(x) = \frac{a}{2} x^2 \qquad f'(x) = a x
$$

One step downhill is

$$
x \leftarrow x - \text{rate} \times a x = (1 - \text{rate} \times a) \, x
$$

So each step multiplies $x$ by the same number. You saw in [Matrices as movement](/ai/maths-for-ai/03-matrices-as-movement#the-same-one-again-and-again) what comes of that. Between −1 and 1 it gets smaller, and otherwise it flies away.

<play-rate />

- With the rate $\frac{1}{a}$, the number is 0. You're there in **one** step.
- With $\frac{2}{a}$ it's −1. You jump from side to side for ever.
- Above that, it gets larger each time.

So **the bend decides the rate**. Where the bend is 4, no rate may be more than 0.5:

```text
x after 10 steps from 1    bend 1        bend 4
rate  0.1                 0.34868       0.00605
rate 0.25                 0.05631       0.00000
rate 0.45                 0.00253       0.10737
rate 0.55                 0.00034       6.19174
rate    1                 0.00000   59049.00000
rate  2.1                 2.59374 492399039.73559
```

Now you understand the long valley. It has the bend 0.2 along its length, and 2 across. Across, a rate above $\frac{2}{2} = 1$ flies away. And at rate 1, each step along the valley still leaves 0.8 of the way. A single rate can't suit both. If a direction bends 1000 times as much as another, you need thousands of steps.

There are two ways out. One is to give each number **a rate of its own**. That's what Adam does, the method that nearly all networks learn with, and you'll build it later on this path. The other one comes now.

## Newton's steps

If $\frac{1}{a}$ is the best rate, why not just use it? Divide the slope by the bend:

$$
x \leftarrow x - \frac{f'(x)}{f''(x)}
$$

That's a jump to the lowest point of the parabola that fits here. If the curve isn't a parabola, you miss a little, and jump again. Take $e^x - 2x$. Its slope is $e^x - 2$, which is 0 at $\ln 2$:

```text
downhill on e^x - 2x from 2     rate 0.1        Newton
step 1                    1.4610943901   1.2706705665
step 2                    1.2300269394   0.8319573037
step 3                    1.0878947690   0.7023505840
step 4                    0.9910928565   0.6931894023
step 5                    0.9216751352   0.6931471815
step 6                    0.8703254039   0.6931471806
ln 2                      0.6931471806
```

At the end, the number of correct digits about doubles with each step. This is called **Newton's method**.

So why don't networks learn like this? With one number there's one bend. With two, there are four: how the slope of $x$ changes with $x$, and with $y$, and the same for the slope of $y$. With a million weights, it's a million times a million. Nobody can store that. And where the ground bends downwards, Newton's step goes up the hill.

::: tip Try it
A bowl has the bend 8. Which rate gets there in one step? Which one is too much? And what happens at 0.2?
:::

## In the project

`Value` gets a third number, its bend. Look at `times`: the slope there has two products, so each of them needs the product rule once more, and the two in the middle are the same:

<<< @/code/projects/ai/steps/05-curvature/src/taylor.zig#value

Then the line, the parabola and the series are only a few lines each:

<<< @/code/projects/ai/steps/05-curvature/src/taylor.zig#near

<<< @/code/projects/ai/steps/05-curvature/src/taylor.zig#series

<<< @/code/projects/ai/steps/05-curvature/src/taylor.zig#newton

```sh
zig build run -- touch    # the line and the parabola that fit, along a curve
zig build run -- series   # e^x, with one part more each time
zig build run -- rate     # sliding, one jump, from side to side, and away
```

<<< @/code/projects/ai/steps/05-curvature/src/main.zig#rate

The tests hold all of it to the numbers: a quarter for the line, an eighth for the parabola, and the limit at $\frac{2}{a}$:

<<< @/code/projects/ai/steps/05-curvature/src/taylor.zig#test

`taylor.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/05-curvature`.

::: code-group
<<< @/code/projects/ai/steps/05-curvature/src/taylor.zig [taylor.zig]
<<< @/code/projects/ai/steps/05-curvature/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/05-curvature) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
