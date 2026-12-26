---
title: "Cross product"
description: "Left or right of where you're going, the area of a triangle, what's inside it, and which way a side in 3D faces: the sums that put solid shapes on a screen."
group: "Vectors"
order: 4
step: 10-cross-product
---

# Cross product

The [dot product](/maths/vectors/09-dot-product) says whether something is in front of you or behind you. It can't say whether it's on your
**left** or on your **right**. For a guard that has to turn towards you, that's the thing to know.

The answer is a second sum, just as short. Multiply crosswise, and subtract:

$$
\begin{aligned}
a \times b &= a_x b_y - a_y b_x \\
\begin{pmatrix} 3 \\ 1 \end{pmatrix} \times \begin{pmatrix} 1 \\ 2 \end{pmatrix} &= 3 \times 2 - 1 \times 1 = 5
\end{aligned}
$$

This is the **cross product**. Above 0, `b` is to the left of `a`. Below 0, it's to the right. At 0 the two are on one line.

<play-cross />

<<< @/code/projects/gfx/steps/10-cross-product/src/vector.zig#cross

## Why that's true

You want a number that's above 0 for everything on your left. The dot product gives one that's above 0 for everything in **front**. So turn your arrow a
quarter turn to the left, and ask for the dot product with that. Left has become the new front.

A quarter turn takes `x, y` to `-y, x`, as you saw in [Adding angles](/maths/angles/06-adding-angles). So

$$
\begin{pmatrix} -a_y \\ a_x \end{pmatrix} \cdot \begin{pmatrix} b_x \\ b_y \end{pmatrix} = -a_y b_x + a_x b_y
$$

That's the cross product, with its two parts the other way round. And as the dot product is about the cosine, this one is about the sine:

$$
a \times b = |a| \times |b| \times \sin(\text{angle from } a \text{ to } b)
$$

The order matters here. Seen from `b`, `a` is on the other side, so $b \times a$ is $-(a \times b)$.

## The area

Two arrows make a slanted box. It's as wide as the first arrow is long, and its height is how far the second reaches away from the first: its length times
the sine. Width times height is the cross product. So the number is also an **area**, and half of the box is a triangle.

$$
\begin{aligned}
&\text{corners } (0, 0), \; (4, 0), \; (0, 3) \\
&\begin{pmatrix} 4 \\ 0 \end{pmatrix} \times \begin{pmatrix} 0 \\ 3 \end{pmatrix} = 4 \times 3 - 0 \times 0 = 12 \text{, and half of it is } 6
\end{aligned}
$$

The sign tells you which way round the corners go: above 0 is to the left, against the clock.

## Inside a triangle

Walk round a triangle, from corner to corner. If you go round to the left, the inside is always on your left. So a point is inside if it's on your left
along **all three** edges. Go round the other way, and it's on the right of all three:

<<< @/code/projects/gfx/steps/10-cross-product/src/triangle.zig#triangle

This little function is how solid shapes get onto a screen. A graphics card asks this question for the pixels of millions of triangles, for
every picture.

::: warning A minus in the other half
A screen often has `y` going down. That's a mirror, and in a mirror left is right. All signs of the cross product change. This course does the sums with `y`
going up, and turns it over only when it draws.
:::

::: tip Try it
You drive along 0, 5. A petrol station is at 3, 4 from you. Work out both products. Is it in front or behind, left or right?
:::

## In 3D

In space, two arrows lie on a flat sheet, and there's one direction that's square to both: straight out of the sheet. The cross product in 3D gives you that
arrow. Hold out your right hand, curl your fingers from `a` to `b`, and your thumb shows it.

<<< @/code/projects/gfx/steps/10-cross-product/src/cube.zig#cross3

It's the same crosswise sum, three times. The last line is the 2D one. The arrow's length is the area of the box, as before.

This is what the [ball](/maths/vectors/09-dot-product) didn't need. On a ball you know which way the surface faces. On a cube, a car or a face made of triangles, you
take two edges of a side and work it out.

## In the project

First the three uses in 2D: left or right, the area, and filling a triangle.

<<< @/code/projects/gfx/steps/10-cross-product/src/main.zig#sides

<<< @/code/projects/gfx/steps/10-cross-product/src/cube.zig#fill

```text
$ zig build run
way there  cross
   1,  3       5  left
   3, -1      -5  right
   4,  2       0  on the line

area 41
         #
         ##
        #####
       ########
      ##########
     #############
    ################
   ###################
  ##########
 #



         ###
      #############
    *###########...
    *********#.....
    **********.....
    **********.....
    **********.....
    **********.....
    **********...
           ***
```

And the last picture is a cube. It has six sides, and each side is two triangles. For each one:

1. Take the cross product of two edges. That's the way it faces.
2. If that points away from you, leave the side out. You can't see it.
3. Otherwise its brightness is the dot product with the light, as on the ball.
4. Fill the two triangles.

<<< @/code/projects/gfx/steps/10-cross-product/src/cube.zig#draw

Step 2 works because the corners of every side are listed in the same way round, seen from outside. A test checks that. For a cube it's also enough: the sides that
face you never cover each other. With two cubes, or a doughnut, you must know which one is nearer.

<<< @/code/projects/gfx/steps/10-cross-product/src/cube.zig#corners

Let it turn, and watch the sides get brighter and darker:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/10-cross-product/src/main.zig#move

<<< @/code/projects/gfx/steps/10-cross-product/src/cube.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/10-cross-product/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/10-cross-product/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/10-cross-product/build.zig [build.zig]
<<< @/code/projects/gfx/steps/10-cross-product/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/vectors/10-cross-product) Quizzes on what you just read, a snippet to predict, a bug to
fix, and this step to build yourself.
:::
