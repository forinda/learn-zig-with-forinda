---
title: "Tools"
description: "Boxes, a round circle with whole numbers only, a bucket of paint that stops at every line, and a mirror."
group: "Pixel art"
order: 3
step: 34-tools
---

# Tools

With a pen alone you can draw everything, if you have a whole evening. In this step the editor gets the tools that every drawing program has: a line, a box, a circle, a bucket of paint and a mirror.

## A circle with whole numbers

A line you have already, from [Lines on pixels](/maths/drawing/27-lines-on-pixels), and a box is four of them. The circle is the interesting one.

You could take a sine and a cosine for it, as in [Sine and cosine](/maths/angles/03-sine-and-cosine), go round in small steps, and round each place to a pixel. But how small are the steps? If they're too large there are gaps, and if they're too small you paint each pixel five times.

There's a better way, and it's close to the trick for lines. A place is on the circle if its [distance](/maths/angles/01-distance) from the middle is the radius:

$$
x^2 + y^2 = r^2
$$

Begin on the far right, at $x = r$ and $y = 0$, and go up pixel by pixel. As you go up, the circle bends to the left. So before each step there's just one question: **stay in this column, or go one to the left?**

Keep a number for that, how much $x^2 + y^2$ is over $r^2$. It starts at 0, and you never need to square anything:

- one up, and $y^2$ grows by $2y + 1$
- one to the left, and $x^2$ shrinks by $2x - 1$

If the number reaches $x$, the pixel is more than half a pixel outside, so go one to the left. That's all.

You also needn't go all the way round. After an eighth, at 45 degrees, stop. Swap $x$ and $y$, and turn their signs round, and each pixel gives you eight:

<play-shape />

## Pouring paint

Click into a shape with the bucket, and it fills up. You had the idea already, if you did the [graphs](/guide/data-structures/31-graphs) in the course: each pixel is joined to its four neighbours.

1. Paint the first pixel, and put it on a pile.
2. Take one from the pile. Look at its four neighbours. Those that still have the old colour are painted, and go onto the pile.
3. Again, until the pile is empty.

<play-bucket />

Two things can go wrong.

**The corners.** Our lines and circles are thin. Where they go aside, two pixels only touch at a corner. If the paint may go through there, it runs out, and floods everything. So it only goes left, right, up and down.

**The same colour again.** Pour red onto red. Which pixels still have the old colour? All of them, for ever, also those that are painted. The program would never stop. So look first whether there's anything to do at all.

And a small thing with a large effect: a pixel is painted *before* it goes onto the pile. So it can't be put there twice, and the pile never gets larger than the picture. That's why the editor can set aside the memory once, at the start.

## A mirror

Faces, helmets, cars from behind, trees: most things are the same on the left and on the right. With the mirror on, each tool works twice, the second time with

$$
x' = \text{width} - 1 - x
$$

Why the 1? The columns count from 0. In a picture with 16 columns, the first is 0 and the last is 15, and they have to change places.

## Look before you paint

For a line you need two places. So press `l` where it starts, go to where it ends, and press space. On the way, the editor already shows you the line.

For that it copies the picture for each frame, draws the shape into the **copy**, and shows that. The picture itself changes only when you press space. With Escape you go on as if nothing had been.

::: tip Try it
A circle has a radius of 3. Which pixels do you get if you start at x = 3, y = 0? Do the first two steps on paper: 1 is added to the number, and then 3.
:::

## In the project

All the shapes end in `put`, which leaves out what's outside. So a circle may stick out of the picture:

<<< @/code/projects/gfx/steps/34-tools/src/shapes.zig#shape

<<< @/code/projects/gfx/steps/34-tools/src/shapes.zig#circle

<<< @/code/projects/gfx/steps/34-tools/src/shapes.zig#bucket

The editor has a few new keys: `l`, `b` and `c` start a shape, `f` pours, and `m` is the mirror.

<<< @/code/projects/gfx/steps/34-tools/src/editor.zig#editor

Even a single pixel is a shape now, a line from the cursor to the cursor. So the mirror works for the pen too, and nobody had to write it twice.

`zig build run` types a house:

<<< @/code/projects/gfx/steps/34-tools/src/main.zig#house

```text
$ zig build run
…
................
................
.......kk.......
......krrk......
.....krrrrk.....
....krrrrrrk....
....krrrrrrk....
...krrrrrrrrk...
..kkkkkkkkkkkk..
...kwwwwwwwwk...
...kwbwwwwbwk...
...kbbbwwbbbk...
...kwbwrrwbwk...
...kwwwrrwwwk...
...kkkkrrkkkk...
................
92 keys for 110 pixels
```

```sh
zig build run -- draw   # the editor
zig build run -- move   # watch the house being drawn, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/34-tools/src/shapes.zig#test

`shapes.zig` is new in this step, and `editor.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/34-tools`.

::: code-group
<<< @/code/projects/gfx/steps/34-tools/src/shapes.zig [shapes.zig]
<<< @/code/projects/gfx/steps/34-tools/src/editor.zig [editor.zig]
<<< @/code/projects/gfx/steps/34-tools/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/pixel-art/34-tools) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
