---
title: "Shapes and counting"
description: "Grow and shrink shapes, close gaps, take away specks, and count the things in a photo. The end of image processing."
group: "Image processing"
order: 7
step: 44-shapes-and-counting
---

# Shapes and counting

How many coins are on the table? You see it at a glance. For a program, it's the hardest question of this whole stage, and it needs nearly all you've learned in it: grey numbers, blur, slopes and lines. Two things are still missing, and both are simple.

## Growing and shrinking

After a cut, or after looking for edges, a photo is only **yes or no** for each pixel. And it's never clean. There are specks that don't belong there, and lines with small gaps.

<play-grow />

- **Grow:** a pixel is on if at least one of the nine around it is on (itself included). Everything gets one pixel fatter all around.
- **Shrink:** a pixel is on only if all nine are on. Everything loses one pixel all around.

Each alone changes the size. But one after the other, the size comes back, and something else is gone:

| | what it does |
|---|---|
| Grow, then shrink | closes small gaps and holes |
| Shrink, then grow | takes away specks and thin lines |

A speck that shrinks to nothing can't grow again. That's all there is to it.

They're really one and the same. If you grow the *yes*, you shrink the *no*. In the program that's a single function.

## Counting

What's one thing? Pixels that hang together. Go through the picture from the top. When you find one that's on and that has no number yet, it belongs to a new thing. Pour paint into it, as with the [bucket](/maths/pixel-art/34-tools#pouring-paint), and give each pixel you reach its number. Then go on. At the end, the last number is the answer.

While pouring, you can measure as well. How many pixels is it? Where's the middle? That's the average of all the places. Does it touch the edge of the photo?

<play-count />

With a cut, it's a matter of luck. If it's low enough for the copper coin in the shade, on the right, then the two at the bottom that touch are one. If it's high, they come apart, but the dark one is gone. In between there's a narrow place, from 93 to 98, where the count is ten. But then only a half of the dark coin is left, and with a little less light, those six numbers would be others.

With *Outlines* it's the other way round. We look at what's **inside** a line. Each coin has its own line all around it, also where two of them touch, and also in the shade. So:

1. Find the edges.
2. Grow them, to close the gaps.
3. Turn yes and no around. Now all is on that's *not* a line: the inside of each coin, and the table.
4. Shrink, then grow, to take away what's tiny.
5. Count the blobs. The one that touches the edge of the photo is the table, so it doesn't count.

::: tip Try it
Draw a line of three pixels, a gap of two, and three more pixels. How often do you have to grow it to close the gap? And how long is it after shrinking just as often? Try it in the figure.
:::

## What it can't do

It counts things that lie on a plain table and have a clear outline. With a patterned tablecloth, it would count the pattern. If two coins overlap, or if one lies at the edge of the photo, it's wrong as well. And above all: it has no idea what a coin *is*. A button would count just the same.

For a machine with a camera above a plain conveyor belt, that's enough, and many work this way. To tell a coin from a button you need something that has seen many of both. That's where a [neural network](/projects/neural-network/02-learning) comes in. Those for photos begin with the very same thing as this stage: small tables of weights that slide over the picture. Only that nobody writes down the weights. The network learns them.

## In the project

Growing and shrinking:

<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/blobs.zig#mask

Finding what hangs together:

<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/blobs.zig#blobs

And the whole way from a photo to the things in it:

<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/blobs.zig#count

```text
$ zig build run
…
 1        at  37,  10     43 pixels inside
 2        at  13,  13    115 pixels inside
 3        at  60,  14    152 pixels inside
 4        at  27,  30     76 pixels inside
 5        at  49,  33    114 pixels inside
 6        at  70,  39     36 pixels inside
 7        at  11,  46    152 pixels inside
 8        at  33,  48     36 pixels inside
 9        at  44,  51     26 pixels inside
10        at  68,  54     22 pixels inside
10 things
```

Ten of ten, each with its colour and its place. The sizes are smaller than the coins, because the grown line has taken some of each. To compare them with one another, they're good enough.

The test tries it with nine photos: small, larger and large, without noise, with some, and with a lot. It's always ten, and each is where a coin is.

```sh
zig build run -- count photo.ppm   # the things in a photo of yours, on a plain ground
zig build run -- move              # step by step, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/main.zig#move

<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/blobs.zig#test

### The end of this stage

You've read photos from files, repaired their light, resized and sharpened them, found their lines and their colours, and counted what's in them. All of it with loops over numbers, without a library.

The last stage goes back to where every program of this part has shown its pictures: the terminal.

`blobs.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/44-shapes-and-counting`.

::: code-group
<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/blobs.zig [blobs.zig]
<<< @/code/projects/gfx/steps/44-shapes-and-counting/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/44-shapes-and-counting) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
