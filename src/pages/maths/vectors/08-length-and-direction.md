---
title: "Length and direction"
description: "How long an arrow is, how to make it exactly 1 long, why players who move diagonally are too fast without it, the arrow that points nowhere, and walking to a target without missing it."
group: "Vectors"
order: 2
step: 08-length-and-direction
---

# Length and direction

A player holds the right key, and the ship moves 4 each second. They hold the up key, and it moves 4 each second. Then they hold
both, and it moves 5.66. Players find out quickly, and from then on everybody runs diagonally.

Many old games had this bug. To see where it comes from, take an arrow apart into two things: how **long** it is, and which **way** it points.

## How long

An arrow 3 across and 4 up is the long side of a triangle. You know this from [Distance](/maths/angles/01-distance):

$$
\text{length} = \sqrt{x^2 + y^2} \qquad \text{for } 3, 4\text{:} \quad \sqrt{9 + 16} = 5
$$

If the arrow is a speed, then its length is what a speedometer shows: how fast, without the direction.

Now the bug. The right key gives 1, 0 and the up key gives 0, 1. Each is 1 long. Together they give 1, 1, and that's $\sqrt{1 + 1}$,
about 1.414. The arrow is 41 percent too long, and so is every step.

## Only the way

Divide both numbers of an arrow by its length. The new arrow points the same way, and it's exactly 1 long:

$$
\begin{aligned}
&\frac{3}{5} = 0.6 \qquad \frac{4}{5} = 0.8 \\
&\text{check:} \quad \sqrt{0.6^2 + 0.8^2} = \sqrt{0.36 + 0.64} = 1
\end{aligned}
$$

An arrow of length 1 is a **unit vector**, and making one is called **normalising**. It's a pure direction. Multiply it by 4 and you
get 4 in that direction, whichever it is.

<play-length />

All these arrows end on a circle with radius 1. That's the circle from [Sine and cosine](/maths/angles/03-sine-and-cosine), so a unit arrow is
$(\cos(a), \sin(a))$ for some angle `a`. You just didn't need the angle to find it.

So nearly every movement is made of the same two parts:

$$
\text{speed arrow} = \text{direction} \times \text{how fast}
$$

## The arrow that points nowhere

What if no key is held? The arrow is 0, 0. Its length is 0, and it has no direction. The sum would be `0 ÷ 0`.

With floats that's not a crash. The answer is `nan`, "not a number", and it spreads: `nan` plus anything is `nan`. The ship's place becomes
`nan`, and it's gone from the screen for good.

In Zig, the type can say that there may be no answer. `unit` returns `?Arrow`, and whoever calls it has to decide what happens then:

<<< @/code/projects/gfx/steps/08-length-and-direction/src/vector.zig#length

::: warning nan slips through checks
A comparison with `nan` is always false. The canvas asks `column < 0 or column >= width`. For `nan` both are false, so the point looks as if it's
on the picture. In the lesson you'll see what happens next. Stop `nan` where it's born, not where it hurts.
:::

## Walk there, and stop

Now you can make a guard walk to a post at an even speed. Take the way there, make it 1 long, and multiply by the step.

But a step of 0.3 doesn't fit evenly into a way of 1. The guard is at 0.9, steps to 1.2, turns round, and steps back to 0.9. It
trembles round the target for ever. So look at how far it still is. If that's no more than a step, you've arrived:

<<< @/code/projects/gfx/steps/08-length-and-direction/src/vector.zig#step

This also takes care of the arrow that points nowhere. At the target, `left` is 0, so the function returns before it divides.

::: tip Try it
On paper: a guard at 1, 1 walks to 7, 9 with steps of 5. Where is it after one step, and after two? After three?
:::

## In the project

First the bug, and the cure. For each pair of keys, an `x` where the player is after a second without `unit`, and an `o` with it:

<<< @/code/projects/gfx/steps/08-length-and-direction/src/main.zig#keys

```text
$ zig build run
   x       o       x
     o           o


   o       x       o


     o           o
   x       o       x


right and up: 1.414 long, so 5.66 a second
made 1 long: 0.707, 0.707, so 4.00 a second

blind careful
  0.3     0.3
  0.6     0.6
  0.9     0.9
  1.2     1.0
  0.9     1.0
  1.2     1.0
  0.9     1.0
```

The `o`s lie on a circle, and the `x`s on a square. On the straight ways the two agree, so you see only the `o`. The `x` in the middle is the
player without a key: the `orelse continue` leaves out its `o`.

The table shows the walkers. The first doesn't check how far it still is, and it never arrives:

<<< @/code/projects/gfx/steps/08-length-and-direction/src/main.zig#overshoot

With `move`, a guard goes round three posts until you press Ctrl+C. Two of the ways are slanted, and it's equally fast on all three:

<<< @/code/projects/gfx/steps/08-length-and-direction/src/main.zig#move

```sh
zig build run -- move
```

Comparing two places with `==` in floats is usually a mistake, because of rounding. Here it's safe: `stepTowards` returns the target
itself at the end, not a sum that comes close to it.

<<< @/code/projects/gfx/steps/08-length-and-direction/src/vector.zig#length-test

In 3D there's one more number, and the length is $\sqrt{x^2 + y^2 + z^2}$. Everything else on this page stays the same.

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/08-length-and-direction/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/build.zig [build.zig]
<<< @/code/projects/gfx/steps/08-length-and-direction/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/vectors/08-length-and-direction) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
