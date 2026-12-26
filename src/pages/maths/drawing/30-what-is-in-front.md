---
title: "What is in front"
description: "Why no order of drawing is always right, and how one more number for each pixel solves it for good."
group: "Drawing"
order: 4
step: 30-what-is-in-front
---

# What is in front

The road in [Perspective](/maths/drawing/29-perspective) was drawn from far to near. The near things came last, and covered what was behind them. That's how painters do it: first the sky, then the hills, then the tree in front.

It's simple, and for a road it's enough. But look at these three planks. Red lies over green, green lies over blue, and blue lies over red:

<play-planks />

Which one is painted first? Red can't be, because green lies under it. Green can't be, because of blue. And blue can't be, because of red. There are six orders, and every one of them is wrong.

It gets worse when things go *through* each other, like a sword through a shield. Then a part of the sword is in front and a part of it behind.

## Ask each pixel

The planks have no order. But look at one single pixel. There, it's always clear which plank is nearest. So don't ask the question for whole things. Ask it for every pixel.

For that, the picture needs a second table, as large as the first. The first holds the **colour** of each pixel, and the second one **how far away** that colour is. Painting a pixel gets one more question:

1. How far away is the new thing at this pixel?
2. Is something nearer there already? Then do nothing.
3. If not, paint it, and write down its distance too.

Now you can draw in any order, and nobody has to sort anything. This second table is called the **depth buffer** or *z-buffer*, and every graphics card has one.

<play-nearest />

## Halfway isn't halfway

A triangle only knows how far away its three corners are. For the pixels in between, you'd mix those by their [shares](/maths/drawing/28-filled-triangles#three-areas), as you did with the colours. But that goes wrong.

Take a floor that starts 2 metres ahead of you and ends at 10 metres. Your eye is 1 metre above it, and the zoom is 50. So it starts 50 / 2 = 25 rows below the horizon, and ends 50 / 10 = 5 rows below it.

What do you see in the middle, 15 rows below the horizon? That's where 50 / distance is 15, so it's **3.33 metres** away. The mix of 2 and 10 would say 6 metres.

You can see it on the road too. The first few metres fill half of the picture, and the kilometres after that share the rest.

But look at what *is* halfway: 15 is exactly between 25 and 5. The rows came from **1 divided by the distance**. So that's the number to mix:

$$
\frac{1}{2} \text{ and } \frac{1}{10} \;\rightarrow\; \frac{0.5 + 0.1}{2} = 0.3 \;\rightarrow\; \frac{1}{0.3} = 3.33
$$

So don't keep the distance in the table. Keep 1 divided by it, and call it the **nearness**. Large means near. And there's a gift in it: 0 stands for "endlessly far", so an empty table is full of zeros.

::: warning Two things in the same place
What if two things are exactly equally far, like a poster that lies flat on a wall? Then tiny rounding errors decide, pixel by pixel, and it flickers when you move. You've surely seen that in a game. It's called *z-fighting*. The cure is to hold the poster a little in front of the wall.
:::

## What it can't do

Glass. A pixel in the table has one colour and one distance. If a window is drawn first, everything behind it is refused, although you should see it through the window. So games draw all the solid things first, in any order, and then the [see-through](/maths/colour/26-see-through-colours) ones from far to near. The old painter still has a job.

::: tip Try it
A wall starts 1 metre away from you and ends 4 metres away. How far away is it at the pixel that's halfway between its two ends?
:::

## In the project

The new picture has both tables. `set` is the three steps from above:

<<< @/code/projects/gfx/steps/30-what-is-in-front/src/depth.zig#depth

A triangle in space sends its corners through the camera. Then it needs to know which pixels are inside, and their shares. `fill.zig` could do that already, but it kept it to itself. Now it hands them out one by one, as an iterator:

<<< @/code/projects/gfx/steps/30-what-is-in-front/src/fill.zig#fill

So `fill.triangle` got very short, and does the same as before.

The planks are long boxes. Each has the same six sides as the [cube](/maths/vectors/10-cross-product), and one end is nearer than the other:

<<< @/code/projects/gfx/steps/30-what-is-in-front/src/planks.zig#planks

The cube had to leave out the sides that face away. Here nobody thinks about that. The back of a plank is further away than its front, and so it never shows.

The program draws the planks in every order. Once it forgets the depth after each plank, like a painter, and once it keeps it:

```text
$ zig build run
order               wrong pixels
                    painted  with depth
red   green blue       1274           0
red   blue  green       628           0
green red   blue        646           0
green blue  red        1287           0
blue  red   green      1269           0
blue  green red         641           0
```

And here's what you can save:

```sh
zig build run -- save planks.ppm   # the picture
zig build run -- depth depth.ppm   # the second table: the lighter, the nearer
zig build run -- move              # they turn, and Ctrl+C stops them
```

Look at `depth.ppm` too. Phones make a picture like that, to blur what's behind a face.

<<< @/code/projects/gfx/steps/30-what-is-in-front/src/main.zig#move

<<< @/code/projects/gfx/steps/30-what-is-in-front/src/depth.zig#test

`depth.zig` and `planks.zig` are new in this step. In `fill.zig` the pixels come out one by one, in `cube.zig` there's only a `pub` more, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/30-what-is-in-front`.

::: code-group
<<< @/code/projects/gfx/steps/30-what-is-in-front/src/depth.zig [depth.zig]
<<< @/code/projects/gfx/steps/30-what-is-in-front/src/planks.zig [planks.zig]
<<< @/code/projects/gfx/steps/30-what-is-in-front/src/fill.zig [fill.zig]
<<< @/code/projects/gfx/steps/30-what-is-in-front/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/30-what-is-in-front/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/drawing/30-what-is-in-front) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
