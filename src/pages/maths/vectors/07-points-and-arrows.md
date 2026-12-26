---
title: "Points and arrows"
description: "Vectors as arrows: the way from one place to another, adding, stretching and turning round, moving by a speed in each frame, and a boat that a river carries along."
group: "Vectors"
order: 1
step: 07-points-and-arrows
---

# Points and arrows

A ship has a place. It also has a speed, a wind that pushes it, and a target it wants to reach. A place is two numbers, an `x` and
a `y`. The other three are two numbers as well, but they mean something else: not **where**, but **how far and which way**.

Such a pair of numbers is a **vector**. Draw it as an arrow. This stage is about arrows, and most of the code that moves things
in a game is made of them.

## An arrow has no place

The arrow 3, 1 says: 3 to the right and 1 up. It says the same wherever you stand. Begin at 0, 0 and it takes you to 3, 1. Begin at
10, 5 and it takes you to 13, 6. It's one arrow, used twice.

A place is a pin on the map, and an arrow is an instruction. In Zig you can give them different types, even though both hold
the same two numbers:

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/vector.zig#arrow

## The way there

You're at `here`, and the target is at `there`. Which arrow takes you to it? Subtract where you are from where you want to be:

$$
\text{way} = \text{there} - \text{here}
$$

$$
\begin{pmatrix} 2 \\ 1 \end{pmatrix} - \begin{pmatrix} -4 \\ -2 \end{pmatrix} = \begin{pmatrix} 2 - (-4) \\ 1 - (-2) \end{pmatrix} = \begin{pmatrix} 6 \\ 3 \end{pmatrix}
$$

You did this already in [Distance](/maths/angles/01-distance) and in [Which way](/maths/angles/04-which-way). Both began with the
arrow and then asked something about it: how long is it, and at what angle?

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/vector.zig#way

Remember the order as "target minus me". The other way round, the arrow points from the target to you.

## One after the other

Follow one arrow, and then a second one from where you ended. Together that's a single arrow, their **sum**: add the two numbers
across, and the two numbers up.

<play-arrows />

The order doesn't matter, just as 3 + 2 and 2 + 3 are the same. That's what makes arrows so useful for a game. The engine, the wind and
a push from another ship are three arrows, from three different parts of the program. Add them in any order, and you have the
movement.

## Longer, shorter, round

Multiply both numbers by 2, and the arrow is twice as long and points the same way. By 0.5, it's half as long. By -1, it's as long
and points back.

This gives you every place **between** two points. Take a part of the way there:

$$
\text{place} = \text{here} + \text{part} \times \text{way} \qquad 0 \text{ is here, } 0.5 \text{ is halfway, } 1 \text{ is there}
$$

You used it in the last step, to draw the edges of the ship. Things that slide from one place to another use it too, and it's often
called **lerp**. More than 1 goes past the target, along the same line.

## A speed is an arrow

Say a boat moves 1.6 to the right and 2 up **each second**. Then in `t` seconds it moves `t` times that arrow. In one frame of a game,
that's a small part of a second:

```text
place = place + speed × frame_seconds
```

Nearly every moving thing in every game has this line. It gives the same speed at 30 frames a second as at 144, because
quicker frames each move it less.

::: warning Places don't add
What is London plus Nairobi? The numbers can be added, but the answer isn't a place that means anything. With two types, the
compiler notices: `moved(here, there)` is an error, because `there` is a `Point` and `moved` wants an `Arrow`. With one type
for both, as many engines have, you must notice it yourself.
:::

::: tip Try it
A river pushes a boat by 1.6, 0 each second. The captain wants to move 0, 2 each second: straight across. Which arrow must the
engine give? Check it by adding the river.
:::

## In the project

First, the way from one place to another, and parts of it:

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/main.zig#way

Then a boat that crosses a river. Its engine pushes it straight up, and the river carries it to the right:

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/main.zig#river

The dots show where the engine alone would take it, and the stars where it really goes:

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/main.zig#crossing

```text
$ zig build run
the way there: 6, 3
   0 of it: at -4, -2
0.25 of it: at -2.5, -1.25
 0.5 of it: at -1, -0.5
   1 of it: at 2, 1
 1.5 of it: at 5, 2.5

   .               *
   .             *
   .            *
   .          *
   .         *
   .       *
   .     *
   .    *
   .  *
   . *
   *
```

The boat always points straight up, and still its way is slanted. It reaches the other side after the same 5 seconds as without a
river, only further along: the river doesn't slow it down.

With `move`, the boat crosses one frame at a time. The line that moves it is the one from above, and when the boat has left
the picture, it starts again:

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/main.zig#move

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/07-points-and-arrows/src/vector.zig#test

Zig has vectors built in, too. `@Vector(2, f32)` can be added with a plain `+`, and the processor may do both additions at once. You
get to use them when there are thousands of arrows. For now a struct with an `x` and a `y` is easier to read.

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/build.zig [build.zig]
<<< @/code/projects/gfx/steps/07-points-and-arrows/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/vectors/07-points-and-arrows) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
