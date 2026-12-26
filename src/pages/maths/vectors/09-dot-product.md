---
title: "Dot product"
description: "Two multiplications and an addition that tell you what's in front of you, how far along your way it is, what's in view, how to slide along a wall, and how bright a surface is."
group: "Vectors"
order: 3
step: 09-dot-product
---

# Dot product

Three questions from three different games:

- Can the guard see you?
- You run into a slanted wall. Which way do you slide?
- How bright is this side of the ball?

They have the same answer: multiply the two `x`s, multiply the two `y`s, and add. That's the **dot product** of two arrows, written $a \cdot b$.

$$
\begin{aligned}
a \cdot b &= a_x b_x + a_y b_y \\
\begin{pmatrix} 3 \\ 4 \end{pmatrix} \cdot \begin{pmatrix} 1 \\ 0 \end{pmatrix} &= 3 \times 1 + 4 \times 0 = 3
\end{aligned}
$$

<<< @/code/projects/gfx/steps/09-dot-product/src/vector.zig#dot

The answer is one number, not an arrow. What does it say?

## The shadow of an arrow

You look to the right, along 1, 0. A target is at 3, 4 from you. The dot product is 3, and that's how far the target is **along the way you
look**. How far it's off to the side doesn't count.

If you look another way, imagine a lamp that shines straight at your line of sight. The arrow to the target throws a shadow on the line, and the dot
product is the length of that shadow. This works in every direction, as long as the arrow you look along is 1 long.

<play-shadow />

The sign alone is often all you need:

| $a \cdot b$ | The two arrows |
| --- | --- |
| above 0 | point roughly the same way: the target is in front of you |
| 0 | are square to each other |
| below 0 | point apart: it's behind you |

## Why that's true

Look at two arrows that are both 1 long, one at angle `a` and one at angle `b`. Then they're $(\cos(a), \sin(a))$ and $(\cos(b), \sin(b))$, and the dot
product is

$$
\cos(a) \cos(b) + \sin(a) \sin(b) = \cos(a - b)
$$

That's the formula from [Adding angles](/maths/angles/06-adding-angles), with a minus. So for two unit arrows, the dot product is the
**cosine of the angle between them**: 1 when they agree, 0 at a quarter turn, -1 when they're opposite.

If the arrows are longer, the answer grows with both lengths. $|a|$ is short for "the length of a":

$$
a \cdot b = |a| \times |b| \times \cos(\text{angle between them})
$$

## In view

A guard sees 60 degrees to each side. Make the way to the target 1 long. Now its dot product with the way the guard looks is a cosine, and
cos(60°) is 0.5. So you're in view if the dot product is **at least** 0.5:

<<< @/code/projects/gfx/steps/09-dot-product/src/vector.zig#sees

It's "at least" because a cosine gets larger as the angle gets smaller. There's no `atan2` here, and no jump at 180 degrees to look out for, as there
was in [Which way](/maths/angles/04-which-way). But the dot product can't tell you whether the target is on your left or on your right. That's the
next step.

## Along a wall

You run at 1, -2 into a slope. The arrow that points straight out of the slope is 0.6, 0.8. It's called the **normal** of the wall, and it's 1
long. How fast do you go into the wall?

$$
\begin{pmatrix} 1 \\ -2 \end{pmatrix} \cdot \begin{pmatrix} 0.6 \\ 0.8 \end{pmatrix} = 0.6 - 1.6 = -1
$$

Below 0, so you're going in, at 1 each second. Take away exactly that part, and what's left goes along the wall:

$$
\begin{pmatrix} 1 \\ -2 \end{pmatrix} + 1 \times \begin{pmatrix} 0.6 \\ 0.8 \end{pmatrix} = \begin{pmatrix} 1.6 \\ -1.2 \end{pmatrix}
$$

Games do this whenever you slide along a wall and don't stick to it:

<<< @/code/projects/gfx/steps/09-dot-product/src/vector.zig#slide

::: warning How long is it?
"Shadow" needs one arrow that's 1 long, and "cosine" needs two. If you forget `unit`, you still get a number, and it's often nearly right. Only
the sign is safe with any lengths.
:::

::: tip Try it
You look along 0.6, 0.8. How far in front of you is something that's 5, 0 away? And something at -4, 3?
:::

## In the project

First the guard. For each target, the dot product of the way there with the way the guard looks. `acos` turns a cosine back into an angle, and here
it's only for you to read:

<<< @/code/projects/gfx/steps/09-dot-product/src/main.zig#guard

```text
$ zig build run
target    dot  angle  seen
 4, 0     1.00      0  yes
 3, 3     0.71     45  yes
 0, 4     0.00     90  no
-3, 4    -0.60    127  no

into the wall: 1.0, along it: 1.6, -1.2

        ####**+
     @@@@%%%#**+=-
   @@@@@@%%##**++=-:
  %@@@@%%%###*++=--:.
 #%%%%%%%##**++==-:...
 ##%%####***++==-:....
 ***#****+++==--:.....
  +++++++===--:......
   -===----::.......
     :::..........
        .......
```

### Light

And then a ball, though nobody drew one. A piece of surface is brightest when it faces the light. If the light comes in at a slant, the same light is
spread over more surface, and each part gets less. How much less? By the cosine of the angle. So

$$
\text{brightness} = \max(0, \; \text{the way the surface faces} \cdot \text{the way to the light})
$$

Here the arrows need a third number, towards you. The dot product just gets a third pair. Zig's built-in vectors multiply all pairs at once, and
`@reduce` adds them up:

<<< @/code/projects/gfx/steps/09-dot-product/src/ball.zig#dot3

For each character, find the place on the ball, work out its brightness, and pick a character that has about as much ink:

<<< @/code/projects/gfx/steps/09-dot-product/src/ball.zig#ball

`y` is known from the row and `x` from the column. The third number comes from Pythagoras, because every place on the ball is 1 from its middle. With `move`,
the light goes round the ball, and you see the phases of the moon:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/09-dot-product/src/main.zig#move

Every 3D game does this sum for every point of the screen, many times a second.

### The same sum, somewhere else

[A neuron](/projects/neural-network/01-a-neuron) multiplies each input by a weight and adds it all up. That's a dot product too, only with
hundreds of pairs. You can read it the same way: how much does the input point in the direction the neuron is looking for?

<<< @/code/projects/gfx/steps/09-dot-product/src/vector.zig#dot-test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/09-dot-product/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/09-dot-product/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/09-dot-product/build.zig [build.zig]
<<< @/code/projects/gfx/steps/09-dot-product/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/vectors/09-dot-product) Quizzes on what you just read, a snippet to predict, a bug to
fix, and this step to build yourself.
:::
