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

Don't take it on trust. The proof is a picture, and you check it by counting the same area twice.

Draw a square whose side is `along + up` — here 3 + 4, so 7 by 7. Put one copy of our triangle in each corner, every
copy turned a quarter turn from the one before. Their long sides then meet and fence off a tilted square in the middle,
and each side of that middle square is a long side of the triangle: `away`.

<svg class="maths-figure" viewBox="-1.1 -1.1 9.2 9.2" role="img" aria-label="A square 7 by 7 holding four copies of the 3-4-5 triangle in its corners, with a tilted square of side 5 in the middle"><path class="grid" d="M0 0H7M0 1H7M0 2H7M0 3H7M0 4H7M0 5H7M0 6H7M0 7H7M0 0V7M1 0V7M2 0V7M3 0V7M4 0V7M5 0V7M6 0V7M7 0V7" /><path class="tri" d="M0 0H3L0 4Z" /><path class="tri" d="M3 0H7V3Z" /><path class="tri" d="M7 3V7H4Z" /><path class="tri" d="M4 7H0V4Z" /><path class="inner" d="M3 0L7 3L4 7L0 4Z" /><path class="edge" d="M0 0H7V7H0Z" /><text class="axis-num" font-size="0.42" x="1.5" y="-0.35" text-anchor="middle">3</text><text class="axis-num" font-size="0.42" x="5" y="-0.35" text-anchor="middle">4</text><text class="axis-num" font-size="0.42" x="7.35" y="1.7" text-anchor="start">3</text><text class="axis-num" font-size="0.42" x="7.35" y="5.3" text-anchor="start">4</text><text class="axis-point" font-size="0.5" x="5.65" y="1.2" text-anchor="middle">5</text><text class="axis-point" font-size="0.5" x="3.5" y="3.9" text-anchor="middle">25</text></svg>

Count the big square two ways.

**Straight across:** it is 7 by 7, so 49.

**Piece by piece:** four triangles and the middle. A right-angled triangle is half the rectangle around it, so each one
is 3 × 4 / 2 = 6, and the four together are 24. The middle is `away` by `away`. The pieces come to 24 + $\text{away}^2$.

Both counts measure the same square, so they are the same number:

$$
\begin{aligned}
49 &= 24 + \text{away}^2 \\
\text{so} \quad \text{away}^2 &= 25
\end{aligned}
$$

And 25 is 9 + 16, which is $3^2 + 4^2$ — the theorem, for this triangle.

Now notice what the counting never used: that the sides were 3 and 4. Call them `a` and `b` and do it again. The big
square is $(a + b)^2$, which multiplies out to $a^2 + 2ab + b^2$. Each triangle is $ab / 2$, so four of them are $2ab$,
and the pieces come to $2ab + \text{away}^2$. Setting the two counts equal:

$$
\begin{aligned}
a^2 + 2ab + b^2 &= 2ab + \text{away}^2 \\
a^2 + b^2 &= \text{away}^2
\end{aligned}
$$

The $2ab$ was on both sides, so it drops out, and what is left is the theorem — for every right-angled triangle, not
only for 3 and 4.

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
