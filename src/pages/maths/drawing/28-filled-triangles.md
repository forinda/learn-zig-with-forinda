---
title: "Filled triangles"
description: "Which pixels are inside a triangle, how its corners' colours run into each other, and how to put triangles side by side without gaps."
group: "Drawing"
order: 2
step: 28-filled-triangles
---

# Filled triangles

A car in a game, a face, a mountain: they're all made of triangles. Hundreds, thousands, millions of them. Why triangles, of all things?

Because three points are always **flat**. A table with four legs can wobble, and one with three legs never does. And every other shape can be cut into triangles. So if you can fill a triangle, you can fill anything.

## Inside or outside?

You had this in [Cross product](/maths/vectors/10-cross-product#inside-a-triangle). Walk round the triangle, from corner to corner. A point is inside if it's on the same side of all three edges.

So ask that for every pixel. But not for every pixel *of the picture*. In a picture with 800 × 800 pixels, a small triangle would need 640,000 questions for perhaps 50 pixels. Look only at the **box** around it: from the leftmost corner to the rightmost one, and from the highest to the lowest.

## Three areas

Take a point P inside the triangle ABC, and draw a line from it to each corner. Now there are three smaller triangles, and together they fill the large one.

If P moves towards A, the small triangle **across** from A gets larger, and the other two get smaller. When P has reached A, it fills everything. So its area tells you how much P belongs to A:

$$
\text{share of A} = \frac{\text{area of PBC}}{\text{area of ABC}}
$$

The same goes for B and C. The three shares are always 1 together. In the very middle they're a third each, and halfway along the edge from A to B they're 0.5, 0.5 and 0.

And you don't have to work out anything new. Those areas are the three cross products from the question before. You ask "is it inside?", and you get the shares as a gift. (The usual name for them is *barycentric coordinates*, if you want to look them up.)

## Mixing three colours

Give each corner a colour, and each pixel gets a mix of the three, by its shares:

$$
\text{colour} = \text{share}_A \times \text{colour}_A + \text{share}_B \times \text{colour}_B + \text{share}_C \times \text{colour}_C
$$

Mix the [light](/maths/colour/24-half-the-light) and not the numbers, as always.

<play-fill />

It works for anything you can put on a corner, not only for colours. How bright it is there, how far away, which part of a photo belongs there. This one formula runs for nearly every pixel of every 3D game.

## No gap, and nothing twice

Put two triangles side by side, so that they share an edge. Some pixels lie **exactly** on it. Who draws them?

- If neither does, there's a crack, and you see the background through it.
- If both do, it looks fine at first. But with [see-through colours](/maths/colour/26-see-through-colours) those pixels are covered twice, and you see a line.

There must be a rule that gives each pixel to exactly one of the two. Every graphics card uses this one: an edge belongs to the triangle that has it on its **left** side, or, if it's flat, at its **top**. For any edge, one neighbour has it on its left and the other on its right. So it always works out.

::: tip Try it
A pixel has the shares 0.2, 0.3 and 0.5. The corners are 0, 100 and 200 metres above the sea. How high is the ground there?
:::

## In the project

Everything is in one function. It first makes sure that the corners go round to the right, so that inside is always above 0:

<<< @/code/projects/gfx/steps/28-filled-triangles/src/fill.zig#fill

`cross` is the cross product with whole numbers. That's what makes the rule for the edges possible: with whole numbers, "exactly on the edge" is exactly 0. With fractions, you'd never be sure. It uses `i64`, because two numbers of a large picture multiplied can get too large for `i32`.

<<< @/code/projects/gfx/steps/28-filled-triangles/src/fill.zig#mixed

The program paints a triangle with a red, a green and a blue corner, and prints a few of its colours:

```text
$ zig build run
(the triangle)

column  colour in row 9
     4  #971ed7
     8  #9775be
    12  #979f9f
    16  #97be75
    20  #97d71e
```

In column 12, right below the red corner, green and blue have equal shares.

This saves a wheel with 24 triangles that all meet in the middle:

```sh
zig build run -- save wheel.ppm
```

Look closely: you won't find the edges between them.

<<< @/code/projects/gfx/steps/28-filled-triangles/src/main.zig#wheel

With `move`, a wheel of six triangles turns in your terminal. The edges move all the time, and still there's never a gap:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/28-filled-triangles/src/main.zig#move

<<< @/code/projects/gfx/steps/28-filled-triangles/src/fill.zig#test

The first test counts. Two triangles make a square of 10 × 10, and one after the other they must fill 100 pixels, no more and no fewer.

`fill.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/28-filled-triangles`.

::: code-group
<<< @/code/projects/gfx/steps/28-filled-triangles/src/fill.zig [fill.zig]
<<< @/code/projects/gfx/steps/28-filled-triangles/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/drawing/28-filled-triangles) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
