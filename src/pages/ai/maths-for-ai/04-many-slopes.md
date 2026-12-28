---
title: "Many slopes at once"
description: "Functions of many numbers as landscapes, one slope for each number, why the gradient points straight uphill, the way down step by step, and what can go wrong on it."
group: "Maths for AI"
order: 4
step: 04-many-slopes
---

# Many slopes at once

So far, one number went into a function. In a network it's thousands or billions: all its weights. And one number comes out that says how wrong it is. How do you turn all those numbers in the right direction at the same time?

You know everything you need. You take one [slope](/ai/maths-for-ai/02-derivatives) for each number. What's new is what they mean together.

## A landscape

Begin with two numbers in and one out:

$$
f(x, y) = x^2 + xy + 2y^2
$$

Think of a map: $x$ runs east, $y$ runs north, and what comes out is how high the land is there. At 2, 1 it's $4 + 2 + 2 = 8$ high. This one is a bowl with its lowest point at 0, 0.

## One number at a time

How steep is it at a place? That depends on where you're heading. So ask first: how steep is it if I go only east? Then $y$ holds still. It's just a number, like 5 or 7, and what's left is an ordinary function of $x$. You know the rules:

$$
\frac{\partial f}{\partial x} = 2x + y \qquad \frac{\partial f}{\partial y} = x + 4y
$$

The first one: $x^2$ gives $2x$. In $xy$, the $y$ is a fixed number, so it gives $y$. $2y^2$ has no $x$ in it and gives 0. The round $\partial$ says "there are more numbers, but they're holding still". It's called a **partial derivative**, and it's nothing new.

At 2, 1 that's $4 + 1 = 5$ to the east, and $2 + 4 = 6$ to the north.

<play-slice />

## The gradient

Put all the slopes in a list, and you have the **gradient**. It's written $\nabla f$:

$$
\nabla f(2, 1) = \begin{pmatrix} 5 \\ 6 \end{pmatrix}
$$

It's as long as the list of numbers that go in. So a network with a million weights has a gradient with a million slopes.

And now the surprise. You only measured to the east and to the north. But that's enough for **every** direction. Go a little way $a$ to the east and $b$ to the north, and the height changes by

$$
5a + 6b
$$

because the two changes add up.

They add up because, close enough in, the hillside is a flat plane - that is what having a slope at the place means
at all. On a plane, walking east and then north raises you by exactly what each leg raises you by on its own, and
the order makes no difference. Step far enough for the surface to bend and this stops being true, which is why the
gradient describes only what happens near the place you measured it.

That's a [dot product](/projects/neural-network/01-a-neuron#vectors-and-the-dot-product): the gradient times your step. You know when it's largest: when both arrows point the same way. So **the gradient points straight uphill**, where it's steepest. Exactly the other way it goes down the fastest. And at right angles to it, the dot product is 0, and you stay at the same height.

<play-compass />

```text
at 2, 1, towards   it's this steep
            0 deg       5.00
           30 deg       7.33
         50.2 deg       7.81
           90 deg       6.00
        140.2 deg       0.00
        230.2 deg      -7.81
```

The largest value, 7.81, is the length of the gradient: $\sqrt{5^2 + 6^2}$. On a map, it always stands at right angles to the line of equal height.

## Downhill

You stand in the fog and want to get to the bottom. You feel which way it goes up, and take a step in the opposite direction. Then you feel again:

$$
\begin{pmatrix} x \\ y \end{pmatrix} \leftarrow \begin{pmatrix} x \\ y \end{pmatrix} - \text{rate} \times \nabla f
$$

This is **gradient descent**. All networks learn like this, with small improvements. The **rate** says how large the steps are. If the slope is large, the step is large too, and near the bottom the steps get smaller by themselves.

<play-valley />

### The long valley

The valley $\frac{x^2}{10} + y^2$ is steep at the sides, and nearly level along the bottom. That's a difficult shape:

```text
x^2/10 + y^2 from 5, 1    after 10 steps    after 50 steps
rate  0.1              4.085    0.107    1.821    0.000
rate  0.5              1.743    0.000    0.026    0.000
rate  0.9              0.687    0.107    0.000    0.000
rate 1.05              0.473    2.594    0.000  117.391
```

With a small rate, $y$ is soon at the bottom, but $x$ creeps. With 0.9, x moves well, and y jumps from one side of the valley to the other. At 1.05 it jumps higher each time and is lost. So the **steepest** direction decides how large the rate may be, and the **flattest** one decides how long it takes. The loss of a real network has valleys like this, only with a million directions. The next step looks at it more closely.

### Two hollows

In the third landscape there are two lowest points. Which one you get to depends on where you begin. Exactly between them there's a pass: there the gradient is 0, and a walk that begins there never leaves. But it isn't the bottom. To the east and west it goes down, and to the north and south it goes up. Such a place is called a **saddle point**.

So a gradient of 0 only says "it's level here". It doesn't say "you've arrived". A walk that comes near a saddle gets slow there, but it only stays if it hits it exactly.

::: tip Try it
$f(x, y) = 3x + y^2$. What's the gradient at 1, 2? Which way do you go down the fastest? And does this land have a lowest point?
:::

## In the project

In the last steps, a `Value` carried one slope with it. Now it carries a list of them, one for each number that goes in. The rules stay the same, and are used once for each:

<<< @/code/projects/ai/steps/04-many-slopes/src/gradient.zig#value

`variable(x, 0)` is the first number: it has the slope 1 for itself and 0 for all the others. You write down a land, and get height and gradient in one go:

<<< @/code/projects/ai/steps/04-many-slopes/src/gradient.zig#lands

<<< @/code/projects/ai/steps/04-many-slopes/src/gradient.zig#gradient

`measured` shows why nobody trains by measuring. It has to work out the height twice **for each number**. With two that's four times. With a million weights it's two million times, for a single step.

But our `Value` doesn't get far either. With a million weights, each number would drag along a million slopes. Networks go through the calculation from the end to the beginning instead, and get all the slopes in one pass. That's [Backpropagation](/projects/neural-network/06-backpropagation).

```sh
zig build run -- slices   # first only x moves, then only y
zig build run -- around   # a turning arrow, and how steep it is there
zig build run -- valley   # downhill, slowly, too fast, and to one of two hollows
```

The map in the terminal is made of letters, `a` for low and on through the alphabet:

<<< @/code/projects/ai/steps/04-many-slopes/src/main.zig#map

```text
$ zig build run -- around
towards 294 degrees:  -3.45
     eeeeeeeee     eeeeeeeee     ffff   gggg   hh
  eeeee        ddddd        eeeee    fff    ggg
 eee     dddddddd   dddddddd     eee    fff   ggg
eee   ddddd       ccc       ddddd   eeee   fff
ee   dddd   ccccccc   ccccccc   dddd   eee   fff
ee   ddd   ccc       b       ccc   ddd   eee   ff
ee   dd   ccc    bbbbb bbbbb    Occ   dd   eee
ee   ddd  ccc   bbb    a    bbb **ccc  ddd   ee
 ee   ddd  ccc   bb   aaaaa   bb **ccc  ddd   ee
  ee   ddd  ccc   bbb    a    bbb **ccc  ddd   ee
   eee   dd   ccc    bbbbb bbbbb   *ccc   dd   ee
ff   eee   ddd   ccc       b       ccc   ddd   ee
 fff   eee   dddd   ccccccc   ccccccc   dddd   ee
   fff   eeee   ddddd       ccc       ddddd   eee
ggg   fff    eee     dddddddd   dddddddd     eee
  ggg    fff    eeeee        ddddd        eeeee
hh   gggg   ffff     eeeeeeeee     eeeeeeeee
```

<<< @/code/projects/ai/steps/04-many-slopes/src/gradient.zig#test

`gradient.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/04-many-slopes`.

::: code-group
<<< @/code/projects/ai/steps/04-many-slopes/src/gradient.zig [gradient.zig]
<<< @/code/projects/ai/steps/04-many-slopes/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/04-many-slopes) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
