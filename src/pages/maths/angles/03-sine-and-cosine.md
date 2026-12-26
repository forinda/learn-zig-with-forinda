---
title: "Sine and cosine"
description: "Sine and cosine as the height and the width of a point on a circle, the values you can work out by hand, why their squares add up to 1, and a wheel with spokes drawn from them."
group: "Angles"
order: 3
step: 03-sine-and-cosine
---

# Sine and cosine

In [Distance](/maths/angles/01-distance) you asked every character on the screen whether it was inside a circle. To
draw a spoke, a clock hand or a wheel that turns, you need the opposite: given an angle, **where** is the point?

## A point going round

Take a circle with a radius of 1 and its middle at 0, 0. Start at the far right, at 1, 0, and walk round it, against
the clock. After some angle `a`, you're at a point with an `x` and a `y`. Those two numbers have names:

$$
\begin{aligned}
x &= \cos(a) & &\text{the cosine: how far across} \\
y &= \sin(a) & &\text{the sine: how far up}
\end{aligned}
$$

That's all they are. No formula with multiplying and adding gives them exactly, so for a long time people looked them
up in printed tables. Zig has them built in, as `@cos` and `@sin`.

<play-circle />

Press Turn and watch the orange line. The sine grows from 0 to 1, shrinks back through 0 to -1, and returns: a smooth
**wave**. Things that swing, bob or pulse in a game often move like this.

## Values you can work out

A few angles need no table, only [Pythagoras](/maths/angles/01-distance).

**0, 90, 180 and 270 degrees** are the points at the far right, top, left and bottom. As (across, up) they are
(1, 0), (0, 1), (-1, 0) and (0, -1).

**45 degrees** is halfway between right and up, so across and up are equal. Call both `s`. The point is 1 away from the
middle:

$$
\begin{aligned}
s^2 + s^2 &= 1 \\
s^2 &= 0.5 \\
s &= \sqrt{0.5} \approx 0.707
\end{aligned}
$$

**30 degrees.** Draw the point at 30 degrees above the line and another at 30 degrees below it. With the middle, they
make a triangle. Two of its sides are radii, 1 long, and the angle between them is 60 degrees. A triangle like that has
three equal sides, so the third is 1 too. The line cuts it in half, so the point is 0.5 up: sin(30°) = 0.5. Across is
then √(1 - 0.25) = 0.866.

**60 degrees** is the same triangle on its side: 0.5 across and 0.866 up.

## Their squares add up to 1

The point is always 1 away from the middle. Pythagoras says what that means for its two numbers:

$$
\cos(a)^2 + \sin(a)^2 = 1 \qquad \text{for every angle } a
$$

If you know one, this gives you the other, apart from its sign. It's a good check too: a program that turns things and
breaks this rule makes them grow or shrink.

## Any circle, anywhere

For a circle with radius 5, everything is 5 times as large. If its middle isn't at 0, 0, add the middle:

<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/circle.zig#point

You'll write this function, or something like it, in every game you make.

It also answers questions about triangles. In a right-angled triangle whose long side is `r`, the side across is
$r \cos(a)$ and the side up is $r \sin(a)$. Ride 200 m up a road that climbs at 5 degrees, and you've gained
200 × sin(5°) = 17.4 m of height.

::: warning Radians, not degrees
`@sin(90)` isn't 1. It's 0.894, the sine of 90 *radians*, which is more than 14 whole turns. The compiler can't warn you, because
both are only an `f32`. Convert first: `@sin(radians(90))`.
:::

::: tip Try it
Without running anything: what are the sine and cosine of 150 degrees? (Compare the point with the one at 30.)
:::

## In the project

A picture needs somewhere to put its points, in any order. `Canvas` is a grid of characters:

<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/canvas.zig#canvas

Two things here come up in all computer graphics. On paper `y` goes up, but rows of text, like rows of pixels, are
counted from the top down, so `plot` turns `y` over. And a point can fall outside the picture, so `plot` checks before
it writes.

Then the wheel: points all round the rim, eight spokes, and the hub.

<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/main.zig#wheel

```text
$ zig build run
degrees  cosine    sine
      0   1.000   0.000
     30   0.866   0.500
     45   0.707   0.707
     60   0.500   0.866
     90   0.000   1.000
    180  -1.000   0.000
    270   0.000  -1.000

      ###########
    ##     .     ##
  ## .     .     . ##
 ##   ..   .   ..   ##
 #      .......      #
 # ........o........ #
 #      .......      #
 ##   ..   .   ..   ##
  ## .     .     . ##
    ##     .     ##
      ###########
```

<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/circle.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/03-sine-and-cosine/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/03-sine-and-cosine/build.zig [build.zig]
<<< @/code/projects/gfx/steps/03-sine-and-cosine/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/angles/03-sine-and-cosine) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
