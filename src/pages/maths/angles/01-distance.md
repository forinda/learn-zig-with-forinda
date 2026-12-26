---
title: "Distance"
description: "Points on a map, why the square of the long side is the squares of the short sides added, how to measure any distance in a game, and how to compare distances without a square root."
group: "Angles"
order: 1
step: 01-distance
---

# Distance

A game is full of questions about distance. Is that rider close enough to draft? Did the wheel touch the stone? Which
corner is nearest? A picture asks them too: a circle is only "everything at the same distance from here".

This section, **Maths for graphics**, teaches the mathematics of drawing and motion from the beginning. You build one
Zig program, `gfx`, step by step. There's no library, and each formula is worked out with numbers you can check on
paper. You need [functions](/guide/basics/07-functions) and [structs](/guide/structure/10-structs), nothing more.

## Two numbers for a place

Pick a spot and call it 0, 0. Any other place is then two numbers: how far **along** (`x`, positive to the right), and
how far **up** (`y`, positive upwards). A rider at `3, 4` is 3 along and 4 up.

You could walk there in 7 steps, 3 one way and 4 the other. A bird goes straight, and its way is shorter. How much
shorter?

## Three sides

Along, up and straight make a triangle, and the corner between along and up is a **right angle**, square like the
corner of a page. For every such triangle:

$$
\text{away}^2 = \text{along}^2 + \text{up}^2
$$

This is **Pythagoras' theorem**. For 3 and 4: 9 + 16 = 25, and 5 × 5 is 25, so the bird flies 5.

<play-distance />

The number that gives 25 when multiplied by itself is the **square root** of 25, written √25.

## Why it's true

Don't take it on trust. Draw a large square with sides of `along + up`, and put four copies of the triangle in its
corners, so that their long sides make a tilted square in the middle:

<svg class="maths-figure" viewBox="-0.2 -0.2 7.4 7.4" role="img" aria-label="A square with sides of 3 + 4, four copies of the triangle in its corners, and a tilted square with sides of 5 in the middle"><path class="edge" d="M0 0H7V7H0Z" /><path class="inner" d="M3 0L7 3L4 7L0 4Z" /></svg>

Now count the area in two ways:

$$
\begin{aligned}
\text{the large square} &= (\text{along} + \text{up})^2 = 7 \times 7 = 49 \\
\text{its parts} &= 4 \text{ triangles} + \text{the middle} = 4 \times 6 + \text{away}^2 = 24 + \text{away}^2
\end{aligned}
$$

A triangle's area is half of along × up: here 3 × 4 / 2 = 6. Both ways count the same area, so $\text{away}^2$ is 49 - 24 = 25.
With letters instead of 3 and 4 it goes the same way:

$$
\begin{aligned}
(a + b)^2 &= a^2 + 2ab + b^2 \\
4 \text{ triangles} + \text{away}^2 &= 2ab + \text{away}^2 \\
\text{so} \quad \text{away}^2 &= a^2 + b^2
\end{aligned}
$$

The `2ab` is on both sides and drops out. Nothing here depended on 3 and 4, so it holds for every right-angled triangle.

## From any point to any other

Riders are rarely at 0, 0. What counts is the *difference* between two places: `along` is `b.x - a.x`, and `up` is
`b.y - a.y`.

<<< @/code/projects/gfx/steps/01-distance/src/geometry.zig#distance

If `b` is to the left, the difference is negative. That's fine: a negative number times itself is positive, so -3 counts
the same as 3. It's also why the distance from `a` to `b` is the distance from `b` to `a`.

## Close enough

Often you don't need the distance, only whether it's below some limit. Then compare the squares, and leave out the
square root:

<<< @/code/projects/gfx/steps/01-distance/src/geometry.zig#within

This gives the right answer because, for numbers that aren't negative, the larger one also has the larger square.
A square root costs the processor more than a multiplication does. One is nothing, but a game that compares every rider
with every other, 60 times a second, does a lot of them.

::: tip Try it
Two riders are at 1, 1 and 7, 9. Work out the distance on paper before you let `distance` do it.
:::

## In the project

`gfx` measures the way from a bike to four riders:

<<< @/code/projects/gfx/steps/01-distance/src/main.zig#table

Then it asks one question for each character on the screen, "are you within 5 of the bike?", and that draws a disc:

<<< @/code/projects/gfx/steps/01-distance/src/main.zig#disc

```text
$ zig build run
along    up   away   in reach
    3     4   5.00   yes
    5     1   5.10   no
   -2    -2   2.83   yes
    0    -6   6.00   no

          #
    #############
  #################
 ###################
 ###################
##########o##########
 ###################
 ###################
  #################
    #############
          #
```

No line of that code knows what a circle looks like. The shape comes from the distance alone.

<<< @/code/projects/gfx/steps/01-distance/src/geometry.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/01-distance/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/01-distance/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/01-distance/build.zig [build.zig]
<<< @/code/projects/gfx/steps/01-distance/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/angles/01-distance) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
