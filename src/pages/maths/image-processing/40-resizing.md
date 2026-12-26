---
title: "Resizing"
description: "Make a photo larger without squares, and smaller without rings that were never there."
group: "Image processing"
order: 3
step: 40-resizing
---

# Resizing

A photo has 4000 columns, and the window has 800. Or the other way round, you want to see the ear of a cat, and it's 30 pixels wide. Pictures are resized all the time, on every page that you open.

For pixel art there was a simple rule, [only whole numbers](/maths/pixel-art/37-save-and-use#larger-but-in-whole-steps). For photos it's different. Nobody minds if a pixel isn't a clean square, as long as the picture looks right.

## Where does the new pixel lie?

Again, we ask from the side of the new picture: which old pixel belongs here? If 80 columns become 200, each new pixel is 0.4 old ones wide. So the middle of new pixel $i$ lies at

$$
(i + 0.5) \cdot 0.4 - 0.5
$$

among the old ones. What are the two halves for? A pixel isn't a point but a small square, and its middle is half a pixel in. Leave them out, and the whole picture moves a little to one side. You hardly see it once. If you resize ten times, the cat has left the picture.

For new pixel 3 that's $3.5 \cdot 0.4 - 0.5 = 0.9$. There is no old pixel 0.9. Now you have a choice.

## Larger

**The nearest one:** 0.9 is close to 1, so take pixel 1. That's what you did for pixel art. In a photo, you get squares and stairs.

**Something in between:** 0.9 is nine tenths of the way from pixel 0 to pixel 1. So mix them like that, one tenth of the one and nine tenths of the other. It's the good old [mix](/maths/motion/19-easing), only with colours. The picture also has rows, so you mix twice: left and right in the row above, left and right in the row below, and then the two results.

<play-zoom />

On the right, there are no squares any more. But look closely: it hasn't become **sharper**. The photo doesn't know more about the coin than its pixels say. You can only choose how to fill the gaps. Programs that make a small photo large and sharp invent what's missing.

## Smaller

Now the other way. 160 columns become 40, so only every fourth pixel has room. The simplest way is to take every fourth, and forget the others.

With many photos, that even goes well. And then comes one with a striped shirt, a brick wall or a fence:

<play-rings />

On the left there are rings all over the place, and they aren't in the picture. What happened? The rings get finer towards the edge. At some point there's one white and one black in every four pixels. Whoever only looks at every fourth sees only the white ones, and then slowly only the black ones, and that looks like a wide ring. You know it from wheels in films that seem to turn backwards. There, too, somebody only looks now and then.

The cure is to leave nobody out. **A new pixel is the average of all the old ones that it covers.** Four times smaller, that's a square of 4 × 4, so 16 pixels. If it doesn't come out even, a pixel that's half covered counts half.

At the edge, where the rings are finer than the new pixels, you now get an even grey. That's the honest answer. There's no room there to show rings.

## In light, please

Averages of colours are averages of **light**, as in [Half the light](/maths/colour/24-half-the-light). Black and white stripes, seen from afar, give half the light, and that's the number 188 and not 128. If you average the numbers, fine patterns get darker when they get smaller. Many programs do it that way, and it's still wrong.

::: tip Try it
100 columns become 25. Which old columns does new pixel 3 cover? And where does its middle lie among the old ones?
:::

## In the project

<<< @/code/projects/gfx/steps/40-resizing/src/resize.zig#place

<<< @/code/projects/gfx/steps/40-resizing/src/resize.zig#nearest

<<< @/code/projects/gfx/steps/40-resizing/src/resize.zig#between

<<< @/code/projects/gfx/steps/40-resizing/src/resize.zig#average

Which one is right depends on where you're going, so the program chooses. It also takes care that a circle stays a circle:

<<< @/code/projects/gfx/steps/40-resizing/src/main.zig#sized

`zig build run` shows both side by side, a coin made larger and rings made smaller. The left one is always the nearest pixel.

```sh
zig build run -- size photo.ppm 200   # makes size.ppm, 200 pixels wide
zig build run -- move                 # zooms in on the coins and out, and Ctrl+C stops it
```

And from now on, every photo that's shown in the terminal gets there with `average`, and not by leaving out pixels as before.

<<< @/code/projects/gfx/steps/40-resizing/src/main.zig#move

<<< @/code/projects/gfx/steps/40-resizing/src/resize.zig#test

`resize.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/40-resizing`.

::: code-group
<<< @/code/projects/gfx/steps/40-resizing/src/resize.zig [resize.zig]
<<< @/code/projects/gfx/steps/40-resizing/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/40-resizing) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
