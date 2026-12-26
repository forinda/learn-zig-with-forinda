---
title: "Edges"
description: "Find the outlines in a photo: where it changes, how fast and which way, and then only the lines that matter."
group: "Image processing"
order: 5
step: 42-edges
---

# Edges

Draw a coin with a pencil. You don't fill it in, you draw a circle. The circle isn't even there: a coin has no line around it. And yet everyone sees at once what it is. Outlines are most of what you need to recognise something.

For a program, that's good news in another way too. The coin in the shade got lost in [Brightness and contrast](/maths/image-processing/39-brightness-and-contrast), because no cut was right for the whole photo. But even in the shade, a coin is brighter than the table **right beside it**.

## Where it changes

An edge is a place where the brightness changes fast. Take a single row of the photo, and draw its brightness as a curve:

<play-slope />

On the table and on a coin the curve is nearly flat. At the edge of a coin it goes up or down steeply. So for each pixel, take the right neighbour minus the left one. That's the orange bars. You know the thought from [Speed and acceleration](/maths/motion/17-speed-and-acceleration): how much something changes from one moment to the next. Here it's from one pixel to the next.

As a table of weights it's $-1$, $0$, $1$. To be less bothered by noise, take the rows above and below as well, with the middle one counting twice:

$$
\begin{pmatrix} -1 & 0 & 1 \\ -2 & 0 & 2 \\ -1 & 0 & 1 \end{pmatrix}
\qquad
\begin{pmatrix} -1 & -2 & -1 \\ 0 & 0 & 0 \\ 1 & 2 & 1 \end{pmatrix}
$$

The left one says how much it changes to the **right**, and the other one, how much it changes **downwards**. They're called Sobel filters. The weights add up to 0, so on an even surface nothing is left.

## An arrow for each pixel

Now each pixel has two numbers, to the right and down. That's an [arrow](/maths/vectors/07-points-and-arrows)! It points to where it gets brighter. Its length says how steep it is there:

$$
\sqrt{\text{right}^2 + \text{down}^2}
$$

And with [`atan2`](/maths/angles/04-which-way) you get its direction.

## From the photo to lines

<play-edges />

*Slope* shows the steepness, with a colour for each direction. The rings are thick, because the blur has spread each edge over a few pixels. In 1986 John Canny described how to make clean lines of that, and it's still the usual way:

1. **Blur a little**, or every speck of noise is an edge.
2. **Slope**, with the two filters.
3. **Ridges.** Think of the steepness as a mountain range. Only the ridge should stay. So each pixel looks at its two neighbours *across* the edge, in the direction of its arrow. If one of them is steeper, the pixel goes.
4. **Follow the lines.** What's left is still full of short scraps in the coins, from noise. A single limit doesn't help: with a low one the scraps stay, and with a high one the outline of the coin in the shade has gaps. So take two. A line has to **begin** at a really steep place. From there, it goes on as long as it's at least a bit steep. Scraps never begin, and gaps are bridged.

The last part is the [bucket of paint](/maths/pixel-art/34-tools#pouring-paint) again, only that it runs along lines.

::: tip Try it
Three rows, each with the numbers 10, 10, 50. What do the two Sobel filters give for the pixel in the middle? Which way does its arrow point?
:::

## In the project

The slope:

<<< @/code/projects/gfx/steps/42-edges/src/edges.zig#slope

Only the ridges:

<<< @/code/projects/gfx/steps/42-edges/src/edges.zig#thin

And following the lines:

<<< @/code/projects/gfx/steps/42-edges/src/edges.zig#follow

All in a row:

<<< @/code/projects/gfx/steps/42-edges/src/edges.zig#find

We take the numbers here and not the light. Your eyes judge a step in the shade by how it looks beside its surroundings, and the numbers are made for that. In light, the shade would hardly count.

`zig build run` shows the three pictures in the terminal, and how much is left each time:

```text
$ zig build run
…
how steep, and which way: 2514 pixels
…
only the ridges: 587 pixels
…
only the lines that begin strong: 462 pixels
```

From 4800 pixels to 462, and you still recognise each coin. Also the one in the shade.

```sh
zig build run -- edges photo.ppm   # makes edges.ppm
zig build run -- move              # both limits go down and up again, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/42-edges/src/main.zig#move

<<< @/code/projects/gfx/steps/42-edges/src/edges.zig#test

`edges.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/42-edges`.

::: code-group
<<< @/code/projects/gfx/steps/42-edges/src/edges.zig [edges.zig]
<<< @/code/projects/gfx/steps/42-edges/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/42-edges) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
