---
title: "Radians"
description: "What pi is, measuring an angle by the arc it cuts, converting between degrees and radians, and how far a wheel rolls when it turns."
group: "Angles"
order: 2
step: 02-radians
---

# Radians

A wheel turns, and the bike moves forward. By how much? To answer that you need a way to measure turning, and there
are two in use: the one you learned at school, and the one that makes the mathematics short.

## Degrees

A whole turn is 360 **degrees**, a half turn 180, and a square corner 90. Why 360? People chose it long ago. It divides
well, by 2, 3, 4, 5, 6, 8, 9, 10 and 12, but nothing about a circle asks for it. Any other number would do.

## Pi

Measure round a wheel, then across it, and divide. You get about 3.14 for a bicycle wheel, a coin or a planet. That
number is **pi**, π = 3.14159…

$$
\text{way round} = \pi \times \text{way across} = 2 \pi \times \text{radius}
$$

The **radius** is the way from the middle to the rim, half the way across. A bicycle wheel's radius is about 0.34 m, so
its way round is 2 × 3.1416 × 0.34 = 2.136 m.

## Measuring with the radius

Here's the other way to measure a turn. Take a string as long as the radius, and lay it along the rim. The angle it
covers is one **radian**.

<play-radians />

How many radians are there in a whole turn? As many as the radius fits round the rim, and you just worked that out: 2π,
about 6.283. Half a turn is π, and a quarter is π/2.

| Turn | Degrees | Radians |
|---|---|---|
| whole | 360 | 2π = 6.283 |
| half | 180 | π = 3.142 |
| quarter | 90 | π/2 = 1.571 |
| one radian | 57.3 | 1 |

Half a turn is both 180 degrees and π radians, so to convert, divide by one and multiply by the other:

<<< @/code/projects/gfx/steps/02-radians/src/angle.zig#convert

(Zig's standard library has these as `std.math.degreesToRadians` and `radiansToDegrees`. Write your own once, then use
those.)

## What radians are good for

One radian covers one radius of rim. So 2 radians cover 2 of them, and half a radian covers half of one:

$$
\text{arc} = \text{angle} \times \text{radius} \qquad \text{the angle in radians}
$$

<<< @/code/projects/gfx/steps/02-radians/src/angle.zig#rolled

And when a wheel rolls without slipping, the rim that touches the road is as long as the road it covers. That's the
answer to the first question: the bike moves by $\text{angle} \times \text{radius}$.

With degrees, the same formula needs a π / 180 in it, and so does nearly every formula in the steps to come. That's why
`@sin` and `@cos`, and those of almost every other language, take radians.

It works the other way round too. A game usually knows how far the bike moved, and has to turn the wheels to match:

$$
\text{angle} = \frac{\text{distance}}{\text{radius}}
$$

A game that skips this has bikes that slide along with their wheels turning at the wrong speed, and people notice.

::: tip Try it
A child's bike has wheels with a radius of 0.17 m, half as large. Over the same kilometre, how many more times do they
turn? Decide first, then change `wheel` and run it.
:::

## In the project

A new file, `src/angle.zig`, holds the functions above. `main` prints a table for a wheel, then turns a kilometre of
road back into turns:

<<< @/code/projects/gfx/steps/02-radians/src/main.zig#table

<<< @/code/projects/gfx/steps/02-radians/src/main.zig#turns

```text
$ zig build run
degrees  radians  rolled
     30    0.524  0.178 m
   57.3    1.000  0.340 m
     90    1.571  0.534 m
    180    3.142  1.068 m
    360    6.283  2.136 m

1 km turns the wheel 2941 radians, 468 times round
```

Look at the second row: 1 radian rolls the wheel 0.340 m, its own radius.

<<< @/code/projects/gfx/steps/02-radians/src/angle.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/02-radians/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/02-radians/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/02-radians/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/02-radians/build.zig [build.zig]
<<< @/code/projects/gfx/steps/02-radians/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/angles/02-radians) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
