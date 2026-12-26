---
title: "Turning in 3D"
description: "Turning in space from the start: three axes, three angles, how they lock up, and quaternions, which keep any turn in four numbers and go smoothly from one to another."
group: "Transforms"
order: 5
step: 16-turning-in-3d
---

# Turning in 3D

On paper, a turn is one number. You can only turn round one point, so all that's left to say is how far.

In space there's more to choose. Hold up your phone. You can turn it like a steering wheel, tip it like a page, or spin it like a door. How do you write down any turn at all?

## Three axes

As with the [ball](/maths/vectors/09-dot-product), x goes to the right, y goes up and z comes towards you. In space you don't turn round a point but round a line, the **axis**.

The steering wheel turns round z. That's the turn you know, and z stays as it is:

$$
\begin{pmatrix} \cos(a) & -\sin(a) & 0 \\ \sin(a) & \cos(a) & 0 \\ 0 & 0 & 1 \end{pmatrix}
$$

The columns still say where the arrows go: "one right", "one up" and now also "one towards you". The third column isn't the
[extra 1](/maths/transforms/14-one-matrix-for-all) here but a real direction. To move things in 3D as well, you add the extra 1 again and have a 4 × 4 matrix. That's what graphics cards work with.

Which way is a turn positive? Point the thumb of your **right hand** along the axis. Your fingers show the way.

## Three angles

A pilot uses three angles, one for each axis:

- **Yaw**: the nose goes left or right, round the upright line.
- **Pitch**: the nose goes up or down, round the line through the wings.
- **Roll**: one wing goes down, round the line from nose to tail.

Three numbers, easy to read and easy to type in. Any position can be written like that. But there's a trap:

<play-angles />

When the nose points straight down, yaw and roll do **the same thing**. Three sliders, but only two ways to turn. This is called **gimbal lock**.

Where does it come from? The three turns are done one after the other. Roll goes round the nose, and yaw goes round the upright line. If the pitch puts the nose *on* the upright line, both go round
the same line.

It isn't only a problem at exactly 90 degrees. Near it, a tiny change of position can need a huge change of the angles, and an animation between them swings around wildly.

## One axis, one angle

Here's a surprising fact, found by Leonhard Euler: however you turn something, and however often, you could have got there with **one** turn round **one** axis.

So a turn is an axis and an angle. No order, no three steps, nothing that can lock. We only need a way to calculate with it.

## Four numbers

A **quaternion** stores exactly that: the axis, the angle, and nothing else. For a turn by $a$ round an axis that's 1 long:

$$
w = \cos\left(\frac{a}{2}\right) \qquad v = \sin\left(\frac{a}{2}\right) \cdot \text{axis}
$$

$w$ is one number and $v$ is an arrow, so there are four numbers. Let's do a quarter turn round the upright axis 0, 1, 0. Half of 90 degrees is 45, and its sine and cosine are both about 0.71:

$$
w = 0.71 \qquad v = \begin{pmatrix} 0 \\ 0.71 \\ 0 \end{pmatrix}
$$

And no turn at all is $w = 1$ with $v = 0, 0, 0$.

**Why half the angle?** To turn a point, a quaternion is used twice, once from each side. Each time does half of the turn. You can see the two uses in the formula, where $v$ is crossed with something twice:

$$
\begin{aligned}
s &= 2 \cdot (v \times p) \\
p' &= p + w \cdot s + v \times s
\end{aligned}
$$

The [cross product](/maths/vectors/10-cross-product) $v \times p$ points sideways, the way that $p$ is about to go. The first part takes the point along that way, and the second pulls it in, back onto its circle.

Try it with our quarter turn and the point 0, 0, 1, straight towards you:

$$
\begin{aligned}
s &= 2 \cdot (0.71, 0, 0) = (1.41, 0, 0) \\
w \cdot s &= (1, 0, 0) \\
v \times s &= (0, 0, -1) \\
p' &= (0, 0, 1) + (1, 0, 0) + (0, 0, -1) = (1, 0, 0)
\end{aligned}
$$

From towards you to the right: a quarter turn, as your right hand says.

## Two turns in one

As with matrices, two quaternions make one. The dot product and the cross product are both in it:

$$
\begin{aligned}
w &= w_2 w_1 - v_2 \cdot v_1 \\
v &= w_2 v_1 + w_1 v_2 + v_2 \times v_1
\end{aligned}
$$

Turn 1 is done first. The order still matters, and you can see why: the cross product changes its sign when you swap its two sides. If both axes are the same, it's zero, and then the order doesn't matter.

You don't have to learn this by heart. Hardly anybody does. Write it once, test it well, and use it.

## Smoothly from one to another

This is where quaternions are at their best. How do you get halfway from one position to another? Mix the four numbers, as you'd mix two points, and make the result 1 long again. That's all.

::: warning Two names for the same turn
Turn by 350 degrees, or by -10: you end up in the same position. That's why a quaternion and the same one with a minus in front of all four numbers are the same turn. When you mix two of them, look at their dot product first.
If it's below 0, flip one. If you don't, your character turns nearly all the way round to look a little to the left.
:::

::: tip Try it
Hold a book in front of you. Tip its top away from you by a quarter turn, then turn it a quarter turn like a door. Remember how it lies, start again, and do the two the other way round. Then find the
one axis for each result.
:::

## In the project

The quaternion is the two formulas from above, and `about` makes one from an axis and an angle:

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/quaternion.zig#quaternion

Three angles are still nice for typing in a position. So we make a quaternion from them, and forget the angles:

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/quaternion.zig#angles

And this is the way from one position to another:

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/quaternion.zig#between

Mixing like this is a little faster in the middle than at the ends. Nobody notices it in an animation. If you need an even speed, look up *slerp*.

First the program shows the lock, and then a brick at the start, halfway and at the end of a turn:

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/main.zig#print

```text
$ zig build run
yaw pitch roll   where the right wing points
 30     0    0    0.87  0.00 -0.50
  0     0  -30    0.87 -0.50  0.00
 30    90    0    0.87  0.00 -0.50
  0    90  -30    0.87  0.00 -0.50

start                    halfway                  end

                                      ==
                                    ****==             %%%%%%%:
    ***************                *******==           =======::
    *+++++++++++++++             ***********            =======::
   **+++++++++++++++           ***********               =======::
   *+++++++++++++++          ***********                  =======::
    +++++++++++++++          *********                     =======::
                               ******                       ======::
                                 **
```

Look at the table. With the plane level, yaw 30 and roll -30 are two different things. With the nose straight down, you can't tell them apart.

The brick is the cube from [Cross product](/maths/vectors/10-cross-product) with other corners. The light and the sides are the same as before:

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/main.zig#brick

With `move`, it turns from one position to the next, and back to the first:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/main.zig#move

A turn must never change a length. That's one of the tests, and it's the first one to write when you program turns:

<<< @/code/projects/gfx/steps/16-turning-in-3d/src/quaternion.zig#test

That's the last step of Transforms. You can now put anything anywhere: scaled, turned, hanging on something else, seen through a camera, and in space. Next, things start to **move** by themselves.

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/quaternion.zig [quaternion.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/part.zig [part.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/place.zig [place.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/table.zig [table.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/matrix.zig [matrix.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/hit.zig [hit.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/build.zig [build.zig]
<<< @/code/projects/gfx/steps/16-turning-in-3d/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/transforms/16-turning-in-3d) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
