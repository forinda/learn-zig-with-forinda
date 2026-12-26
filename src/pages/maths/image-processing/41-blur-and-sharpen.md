---
title: "Blur and sharpen"
description: "A small table of weights that slides over a photo. With one table it gets soft, and with another it gets sharp."
group: "Image processing"
order: 4
step: 41-blur-and-sharpen
---

# Blur and sharpen

Up to now, each pixel was on its own. Brighter, darker, black or white: only its own number mattered. But a pixel that's much brighter than all around it is probably noise. And where many dark ones meet many bright ones, there's an edge. To see something like that, you have to look at the **neighbours**.

## The noise has to go

Each pixel of our photo is a little off, some too bright, others too dark. That's chance. And what helps against chance is an average: if you add up nine pixels, the mistakes cancel each other out, at least for the most part.

So for each pixel, take the nine in a square of 3 × 3 around it, and make their average the new pixel. The photo gets softer, and the noise gets less.

## Weights

An average of nine is: each times $\frac{1}{9}$, and then add up. Write these nine numbers down as a little table:

$$
\begin{pmatrix} \frac19 & \frac19 & \frac19 \\[2pt] \frac19 & \frac19 & \frac19 \\[2pt] \frac19 & \frac19 & \frac19 \end{pmatrix}
$$

And now comes the idea that this whole stage is built on. **What if there are other numbers in the table?** The program stays the same: lay the table on the photo, multiply each pixel by the weight that lies on it, add up, and write the sum down as the new pixel. Then move the table on by one.

<play-weights />

Such a table is called a **filter**, or a kernel. *Shift* takes the pixel to the left and nothing else, so the whole photo moves to the right. *Sharpen* takes the pixel five times, and its four neighbours away again:

$$
\begin{pmatrix} 0 & -1 & 0 \\ -1 & 5 & -1 \\ 0 & -1 & 0 \end{pmatrix}
$$

On an even surface that's $5n - 4n = n$, so nothing happens. But if the pixel is a little brighter than its neighbours, it's now a lot brighter. All differences get larger, and that looks sharp.

Look at the table and at the coins after sharpening. They're full of specks. For the filter, noise is a difference like any other. So **sharpen last**, and only when the noise is gone.

In all three tables, the weights add up to 1. That's why the photo stays as bright as it was.

You'll meet these little tables again. A neural network that recognises pictures is made of thousands of them, and nobody has written them by hand. It has found the weights by itself, [while it learned](/projects/neural-network/02-learning).

## At the edge

What about the pixel in the corner? Five of its nine neighbours don't exist. You could treat them as black, but then you get a dark border. We take the pixel at the edge instead, as if the photo went on with the same colours. Nobody notices.

## A better blur

If you blur a lot with nine equal weights, you get square spots. What's closer should count more. The best weights fall off to the sides like a **bell**, slowly at first, and then quickly:

$$
e^{-x^2 / 2w^2}
$$

It's named after Gauss, and $w$ says how wide the bell is.

<play-blur />

A wide blur is a lot of work. For five pixels to each side, it's a table of 11 × 11, so 121 pixels to add up for each new one. For twenty it's 1681.

But the bell has a wonderful property. First blur only along the **rows**, with the eleven weights in a line. Then blur the result along the **columns**, with the same eleven. That gives exactly the same picture. And it's 22 instead of 121.

Why? The weight at a place in the table is the weight of its column times the weight of its row. So you can do one after the other.

## Sharpen with a blur

The bell also makes a better sharpen. Think about what the blur takes away: everything fine, the edges and the small spots. So

$$
\text{fine} = \text{photo} - \text{blurred}
$$

Add that to the photo once more, and the fine things stand out. Every photo program has a slider for it. Don't overdo it, though. In the figure, set it to 4, and you get a dark ring around each coin. You see that on photos in the net all the time.

::: tip Try it
Nine pixels: eight of them are 10, and the one in the middle is 100, a bright speck. What does the average make of the middle one? And what does *Sharpen* make of it?
:::

## In the project

With weights below 0, a sum can also be less than 0. So we count in fractions, on a **plane** with one number for each pixel:

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig#plane

The filter itself:

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig#filter

The bell in two passes, and the sharpening that comes from it:

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig#bell

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig#sharpen

A colour photo is three planes, one for the light of each colour:

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig#colors

`zig build run` shows a piece of the photo, then blurred, and then sharpened again:

```text
$ zig build run
…
the photo, blurred, and then sharpened again

noise on the table: 2.7, blurred 0.9, sharpened 1.5

radius   one pass   two passes
     1          9            6
     2         25           10
     5        121           22
    20       1681           82
```

Blurring takes away two thirds of the noise. Sharpening brings back the edges, and only a part of the noise with them.

```sh
zig build run -- blur photo.ppm 5      # makes blur.ppm, five pixels to each side
zig build run -- sharpen photo.ppm 2   # makes sharpen.ppm
zig build run -- move                  # the table slides over the coins, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/main.zig#move

<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig#test

`filter.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/41-blur-and-sharpen`.

::: code-group
<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/filter.zig [filter.zig]
<<< @/code/projects/gfx/steps/41-blur-and-sharpen/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/41-blur-and-sharpen) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
