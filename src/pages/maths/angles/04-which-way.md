---
title: "Which way"
description: "From a direction back to an angle: why the slope alone isn't enough, atan2 in all four quarters, the jump at 180 degrees, and the shortest way to turn."
group: "Angles"
order: 4
step: 04-which-way
---

# Which way

[Sine and cosine](/maths/angles/03-sine-and-cosine) took an angle and gave you a point. A game asks the opposite just as
often. The rider is here, the wheel to follow is there: at what angle is it? A guard faces the player, a cannon aims, an
arrow on the screen points at the next checkpoint. It's the same question each time.

## The way there

The angle depends on how far across and how far up the target is **from you**, so subtract first, as you did for the
[distance](/maths/angles/01-distance):

$$
\begin{aligned}
\text{across} &= x_{\text{target}} - x_{\text{me}} \\
\text{up} &= y_{\text{target}} - y_{\text{me}}
\end{aligned}
$$

Turn it round, `me - target`, and the arrow points straight away from the target. That's how something flees.

## The slope isn't enough

How steep is the way there? Divide: `up / across`. This **slope** depends only on the angle, not on how far away the
target is, because on a circle it's $\frac{\sin(a)}{\cos(a)}$, and the radius drops out. That number is called the **tangent** of the
angle, and the function that goes back from the slope to the angle is `atan`, the arc tangent.

It works for a target at 3, 4: the slope is 1.33, and the angle 53.1 degrees. Now try the opposite direction, -3, -4:

$$
\frac{4}{3} \approx 1.33 \qquad \frac{-4}{-3} \approx 1.33 \quad \text{the same slope}
$$

The two minus signs cancel out, and `atan` can't know they were there. It answers 53.1 degrees for both, and so half
the time it points exactly the wrong way. Straight up is trouble too: `across` is 0, and nothing can be divided by 0.

## atan2 looks at both

The repair is to keep the two numbers apart. Their signs say which quarter the target is in:

```text
              up +
   across -         |   across +
   90 to 180        |   0 to 90
 -------------------+-------------------
   -180 to -90      |   -90 to 0
              up -
```

`atan2(up, across)` does that. It gives the right angle in every quarter, and straight up and down as well. Nearly every
language has it.

<play-direction />

On the right half the two agree, and the blue line hides under the orange one. Cross to the left half, and `atan` is half a
turn off.

::: warning Up comes first
It's `atan2(y, x)`, not `atan2(x, y)`, because it stands for `y / x`. Swap them, and the program still compiles and
still gives angles. They're mirrored, so right becomes up and up becomes right.
:::

In Zig it's in the standard library:

<<< @/code/projects/gfx/steps/04-which-way/src/direction.zig#towards

If the two places are the same, there is no direction. `atan2(0, 0)` answers 0, straight right. If that matters in your
game, check for it before you ask.

## Where the angles jump

Angles from `atan2` run from -180 to 180 degrees. Going round, they grow to 180 on the far left, and the next one is -179.
The direction hardly changed, but the number jumped by nearly a whole turn.

So don't subtract two angles and trust the answer. You face 170 degrees and want to face -170:

$$
-170 - 170 = -340 \qquad \text{almost all the way round, clockwise}
$$

But 170 and -170 are only 20 degrees apart, across the jump. A guard that turns by -340 spins like a top. A whole turn changes
nothing, so add or take away 360 until the answer is between -180 and 180: -340 + 360 = 20.

`@mod` does this without a loop. It gives what's left after dividing, and for a positive divisor that's never negative.
Add half a turn, take the rest after whole turns, and remove the half again:

<<< @/code/projects/gfx/steps/04-which-way/src/direction.zig#turn

$$
\begin{aligned}
&\text{from } 170 \text{ to } {-170} \text{, in degrees:} \\
&{-340} + 180 = -160 \\
&{-160} \bmod 360 = 200 \\
&200 - 180 = 20
\end{aligned}
$$

A positive answer means turn counterclockwise, a negative one clockwise. To turn smoothly, turn by a part of the answer
in each frame.

::: tip Try it
Work out `turn` from 10 degrees to 350, and from 0 to 180. For the second, both ways round are equally short. Which one does
`turn` choose?
:::

## In the project

The first part of the program compares `atan` and `atan2` for a rider in each quarter:

<<< @/code/projects/gfx/steps/04-which-way/src/main.zig#table

Then it draws a **field** of directions. Every place on the screen asks which way the target is and shows the answer as a
character. There are only eight that look like arrows, so the angle is rounded to the nearest eighth of a turn:

<<< @/code/projects/gfx/steps/04-which-way/src/direction.zig#arrow

<<< @/code/projects/gfx/steps/04-which-way/src/main.zig#field

```text
$ zig build run
along    up   slope    atan   atan2
    3     4    1.33    53.1    53.1
   -3     4   -1.33   -53.1   126.9
   -3    -4    1.33    53.1  -126.9
    3    -4   -1.33   -53.1   -53.1

 \ \ \ \ \ \ v v v / /
 \ \ \ \ \ \ v v v / /
 > > > \ \ \ \ v / / /
 > > > > > \ \ v / / <
 > > > > > > > o < < <
 > > > > > / / ^ \ \ <
 > > > / / / / ^ \ \ \
 / / / / / / ^ ^ ^ \ \
 / / / / / / ^ ^ ^ \ \
 / / / / / ^ ^ ^ ^ ^ \
 / / / / / ^ ^ ^ ^ ^ \

170 to -170: subtract -340, turn 20
```

Put a rider anywhere on this picture, let it follow the arrows, and it arrives at the `o`. Games move crowds this way: one
field, and every walker only reads the arrow under its feet.

The first test takes a hundred angles to a point with `pointAt` and back with `towards`. If either were wrong in any
quarter, it would show:

<<< @/code/projects/gfx/steps/04-which-way/src/direction.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/04-which-way/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/04-which-way/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/04-which-way/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/04-which-way/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/04-which-way/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/04-which-way/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/04-which-way/build.zig [build.zig]
<<< @/code/projects/gfx/steps/04-which-way/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/angles/04-which-way) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
