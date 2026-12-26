---
title: "Small pixels"
description: "Little pictures that you write as text, a colour that means nothing at all, and two square pixels in every character of the terminal."
group: "Pixel art"
order: 1
step: 32-small-pixels
---

# Small pixels

Mario was 12 pixels wide and 16 pixels high. That's 192 little squares, with three colours, and hundreds of millions of people know him.

In this stage you build your own editor for pictures like that, in the terminal. With a pen, a bucket of paint, undo, and frames that move. At the end, a rider that you've drawn yourself rides in the race game of the course.

First you need two things: a way to **write down** a small picture, and pixels that are small enough.

## A picture as text

A picture like that is called a **sprite**. The simplest way to write one down is to type it, with one character for each pixel:

<play-sprite />

Each colour gets a letter, its **mark**. The list of marks and their colours is the **palette**. So the picture itself doesn't hold any colours, only marks. That has a nice side: change one colour in the palette, and it changes everywhere. Give the same rider a green jersey, and you have a second team. Old games did exactly that, because there was no memory for two riders.

And it's plain text. You can write it in your code, see in a diff what changed, and send it in a message.

## The colour that isn't one

A sprite is always a rectangle, and a rider isn't. So one mark means **nothing here**. We take the dot. Where it stands, you paint nothing at all, and the background stays as it is:

<play-stamp />

That's not the same as a see-through colour in [See-through colours](/maths/colour/26-see-through-colours). There's nothing in between here: a pixel is there, or it isn't.

Painting a sprite into a picture is called **stamping**. For each mark that isn't a dot, look up its colour, and set the pixel. If a part of it lies outside of the picture, that part is left out. That's how the rider can come in from the side.

## Two pixels in one character

So far, each pixel in the terminal was two spaces wide, because a character is about twice as tall as it's wide. It works, but the pixels are huge.

There's a character that helps: `▀`, the upper half of a block. A character always has **two** colours, its own and the one behind it. So the upper half is painted with the first, and the lower half with the second:

```text
 upper pixel ─ the colour of the character
 lower pixel ─ the colour behind it
```

One character, two pixels, and each of them is square. The rider now needs 18 × 8 characters instead of 36 × 16.

It also has less to send. Each change of colour is a message of about 18 bytes, and most neighbours have the same colour. So `show` remembers which colours the terminal is using, and speaks up only if one changes. That matters once you draw 30 pictures in a second.

::: tip Try it
Your terminal is 80 characters wide and 24 high. How many small pixels fit into it?
:::

## In the project

The palette, and the mark for "nothing":

<<< @/code/projects/gfx/steps/32-small-pixels/src/sprite.zig#palette

And the sprite. `parse` is strict: a line that's too short is an error, and so is a mark that isn't in the palette. If you mistype something, you want to hear about it, and not wonder about a hole in a wheel.

<<< @/code/projects/gfx/steps/32-small-pixels/src/sprite.zig#sprite

Here's a rider to start with:

<<< @/code/projects/gfx/steps/32-small-pixels/src/rider.zig#rider

And the small pixels:

<<< @/code/projects/gfx/steps/32-small-pixels/src/half.zig#show

If the picture has an odd number of rows, the last line has no lower pixel. Then the terminal's own background stays there.

The program shows the rider in both ways, and counts what each of them sends:

```text
$ zig build run
…
large: 36 x 16 characters, 7028 bytes
small: 18 x 8 characters, 2326 bytes
```

A quarter of the space, and a third of the bytes. Now let the rider go:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/32-small-pixels/src/main.zig#move

<<< @/code/projects/gfx/steps/32-small-pixels/src/sprite.zig#test

`sprite.zig`, `half.zig` and `rider.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/32-small-pixels`.

::: code-group
<<< @/code/projects/gfx/steps/32-small-pixels/src/sprite.zig [sprite.zig]
<<< @/code/projects/gfx/steps/32-small-pixels/src/half.zig [half.zig]
<<< @/code/projects/gfx/steps/32-small-pixels/src/rider.zig [rider.zig]
<<< @/code/projects/gfx/steps/32-small-pixels/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/pixel-art/32-small-pixels) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
