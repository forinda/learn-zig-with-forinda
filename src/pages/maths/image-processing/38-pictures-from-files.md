---
title: "Pictures from files"
description: "Read a photo into your own program, turn it, flip it, cut a piece out, and make it grey the way your eyes see it."
group: "Image processing"
order: 1
step: 38-pictures-from-files
---

# Pictures from files

So far you made every picture yourself. Now it goes the other way: here's a photo, and you want something **from** it. Make it sharper. Find the edges. Count the coins on the table.

A phone does that when it cleans up a picture taken at night. A car does it to see the lines on the road. It's called **image processing**, and it needs less than you'd think. A picture is a table of numbers, and all that happens in this stage is sums with neighbours in a table.

At the end of the stage, your program looks at a photo of coins and says how many there are.

## Where the photo comes from

Photos are mostly JPEG files. Unpacking one is a course of its own, so we let another program do it. [ImageMagick](https://imagemagick.org) turns any picture into a PPM, the simple format from [Lines on pixels](/maths/drawing/27-lines-on-pixels):

```sh
magick photo.jpg -resize 800x photo.ppm
```

You've already written that format. To read it, go the same way back: `P6`, the width, the height, 255, one line end, and then three bytes for each pixel.

If you don't have a photo at hand, that's no problem. The program takes one of its own: ten coins on a table, with a lamp on the left side, and the noise that a cheap camera makes. We'll use it for the whole stage. It's a good test, because we know what's in it.

## Cut, flip and turn

A pixel at column $x$ and row $y$ has its place in the list at

$$
y \cdot \text{width} + x
$$

Everything that only moves pixels about is that sum, with other numbers in it:

- **Cut a piece out:** start at another corner, $x + \text{left}$ and $y + \text{top}$.
- **Flip:** the column counts from the other side, $\text{width} - 1 - x$. That's the mirror from [Tools](/maths/pixel-art/34-tools#a-mirror).
- **Turn:** rows become columns, and the picture is now as wide as it was high.

<play-photo />

For turning, it's easy to get lost. So always ask from the side of the **new** picture: which old pixel belongs here? Then each new pixel is filled exactly once, and there are no holes. That question comes back in every step of this stage.

## Grey, as you see it

Many things are easier with one number for each pixel instead of three. How bright is it? So we make the picture grey first.

The obvious way is the middle of the three numbers. Try it with a strong blue:

<play-gray />

The plain middle is far too bright. Your eyes don't treat the three lights equally. Green looks bright, and blue hardly gives any light at all. That's been measured with many people, and the result is this:

$$
0.2126 \cdot R + 0.7152 \cdot G + 0.0722 \cdot B
$$

You know these three numbers from [Lightness, strength and hue](/maths/colour/25-lightness-strength-and-hue). They only work with **light**, and not with the numbers from the file. So first turn the numbers [into light](/maths/colour/24-half-the-light), then add them up, and then turn the result back.

::: tip Try it
A photo has 4 columns and 3 rows. Where in the list is the pixel at column 2 and row 1? And after flipping it, which pixel is at that place?
:::

## In the project

Reading a file, with all the checks. Files come from outside, so nothing about them is certain:

<<< @/code/projects/gfx/steps/38-pictures-from-files/src/photo.zig#read

Grey:

<<< @/code/projects/gfx/steps/38-pictures-from-files/src/photo.zig#gray

Flip, turn and cut:

<<< @/code/projects/gfx/steps/38-pictures-from-files/src/photo.zig#move

And the photo of coins. It's drawn with circles, and then it gets worse on purpose, with a lamp on one side and noise. A picture that's too clean would make everything look easier than it is:

<<< @/code/projects/gfx/steps/38-pictures-from-files/src/coins.zig#coins

```text
$ zig build run
…
the photo: 80 x 60, a piece: 32 x 20, turned: 20 x 32
              number   looks
red               85     127
green             85     220
blue              85      76
yellow           170     247
```

Red and green have the same plain middle, and look so different.

With a photo of your own:

```sh
zig build run -- show photo.ppm   # look at it in the terminal
zig build run -- gray photo.ppm   # makes gray.ppm, and there's also flip and turn
zig build run -- move             # a window wanders over the coins, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/38-pictures-from-files/src/main.zig#move

<<< @/code/projects/gfx/steps/38-pictures-from-files/src/photo.zig#test

`photo.zig` and `coins.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/38-pictures-from-files`.

::: code-group
<<< @/code/projects/gfx/steps/38-pictures-from-files/src/photo.zig [photo.zig]
<<< @/code/projects/gfx/steps/38-pictures-from-files/src/coins.zig [coins.zig]
<<< @/code/projects/gfx/steps/38-pictures-from-files/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/38-pictures-from-files) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
