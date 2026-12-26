---
title: "Did it hit?"
description: "Collisions from the sums you know: circles, boxes, a circle at a box, a ray at a circle, why fast bullets fly through walls, and how a ball bounces."
group: "Vectors"
order: 5
step: 11-did-it-hit
---

# Did it hit?

A bullet and a ship. A ball and a wall. The mouse and a button. Most of what happens in a game begins with the same question, and you have
everything you need to answer it. This page puts the stage together.

There's no single answer for every shape. So games wrap their things in simple ones, circles and boxes, and ask about those.

## Two circles

Two circles touch if their middles are no further apart than **both radii together**. That's `within` from
[Distance](/maths/angles/01-distance), with a larger reach:

<<< @/code/projects/gfx/steps/11-did-it-hit/src/hit.zig#circles

A circle looks the same however you turn it, so this test never needs an angle. It's the cheapest one there is.

## Two boxes

Take upright boxes. Look only from left to right: do they overlap there? Then only from bottom to top. They touch if they overlap **both** ways.

It's tempting to ask if a corner of one is in the other. But think of a cross made of two planks: they overlap in the middle, and no corner is
inside anything.

## A circle and a box

Find the place in the box that's **nearest** to the middle of the circle. Then you only need a distance. And the nearest place is easy: push `x` into
the box's range, and push `y` into its range. That's what `clamp` does.

$$
\begin{aligned}
&\text{box from } (0, 0) \text{ to } (4, 2) \text{, circle at } (4.8, 2.8) \text{ with radius } 1 \\
&\text{nearest: } (4, 2) \text{, away: } \sqrt{0.8^2 + 0.8^2} \approx 1.13 \text{, so no touch}
\end{aligned}
$$

<<< @/code/projects/gfx/steps/11-did-it-hit/src/hit.zig#box

This idea goes far beyond boxes: if you can find the nearest place in a shape, you can hit it with a circle.

## The bullet that flew through the wall

A game looks at the world once per frame. A bullet that flies 8 in each frame is at 0, then at 8, then at 16. A target at 5 is never touched, though
the bullet went straight through it. Between the frames nobody looked.

Smaller steps make it rarer. The real cure is to ask another question: not "does it touch now?" but "what does it hit **on the way**?" For that you need
a ray.

## A ray and a circle

A ray starts somewhere and goes on in one direction, 1 long. Take the arrow from its start to the middle of the circle, and ask your two products:

- the dot product with the direction: how far **along** the ray is the place beside the middle?
- the cross product: how far **aside** does the ray pass?

If `aside` is more than the radius, the ray misses. Otherwise it goes in a little before the place beside the middle. How much before? Pythagoras: the
radius is the long side of a triangle, and `aside` is one of the others.

$$
\text{half} = \sqrt{\text{radius}^2 - \text{aside}^2} \qquad \text{hit after} = \text{along} - \text{half}
$$

<play-ray />

<<< @/code/projects/gfx/steps/11-did-it-hit/src/hit.zig#ray

Two cases are easily forgotten. If the circle is **behind**, the sum gives a distance below 0. And a ray that **starts inside** has hit at once.

::: warning Is the direction 1 long?
Both products count in units of the direction's length. With a direction that's 8 long, `along` is 8 times too large. Use `unit` first, and compare the
answer with the length of the step.
:::

::: tip Try it
A ray starts at 0, 0 and goes along 0.6, 0.8. A circle with radius 5 has its middle at 10, 5. Work out `along`, `aside` and the distance to the hit.
:::

## And then it bounces

When you ran into a wall in [Dot product](/maths/vectors/09-dot-product), `slide` took away the part of your speed that goes into it. A ball gets that
part back, the other way. So take it away **twice**:

<<< @/code/projects/gfx/steps/11-did-it-hit/src/hit.zig#bounce

The check for "already on the way out" matters. Without it, a ball that's still a little inside the wall in the next frame turns back **into** it, and it
trembles there for ever.

## In the project

First the bullet. It never touches the target, but the ray sees it on the way:

<<< @/code/projects/gfx/steps/11-did-it-hit/src/main.zig#bullet

Then eleven rays from the left, one for each row, at a ball that isn't drawn at all:

<<< @/code/projects/gfx/steps/11-did-it-hit/src/main.zig#rays

```text
$ zig build run
frame 0: bullet at  0, touches: false, on the way: true
frame 1: bullet at  8, touches: false, on the way: false
frame 2: bullet at 16, touches: false, on the way: false

-----------------------
-----------------------
-------------#
---------#
-------#
-------#
-------#
---------#
-------------#
-----------------------
-----------------------
```

You see the front of the ball, only from where the rays stopped. A robot vacuum cleaner finds its way like this, and there's a way of making pictures that sends one
ray through every pixel: **ray tracing**.

With `move`, a ball bounces off four walls and a pillar:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/11-did-it-hit/src/main.zig#move

Every wall is a point and an arrow that points out of it, and the dot product gives the distance to it. At the pillar, "straight out" is the arrow from its nearest
place to the ball. So the ball bounces off a corner at a slant, and nobody wrote a line for corners.

This ball moves only 0.2 in each frame, so checking where it is now is enough.

<<< @/code/projects/gfx/steps/11-did-it-hit/src/hit.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/11-did-it-hit/src/hit.zig [hit.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/build.zig [build.zig]
<<< @/code/projects/gfx/steps/11-did-it-hit/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/vectors/11-did-it-hit) Quizzes on what you just read, a snippet to predict, a bug to
fix, and this step to build yourself.
:::
