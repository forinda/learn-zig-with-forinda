---
title: "Lines on pixels"
description: "A picture is a table of colours. How to choose the pixels of a straight line with whole numbers only, and how to save your first picture file."
group: "Drawing"
order: 1
step: 27-lines-on-pixels
---

# Lines on pixels

Up to now, others have done the drawing for you: the browser in the figures, and characters in the terminal. In this stage you do it yourself, dot by dot. At the end there's a road in 3D, with light and shade, and every dot of it comes from your code.

It starts with the simplest thing there is, a straight line. And that's harder than it sounds.

## A picture is a table

Go close enough to a picture on your screen, and it's made of little squares, each in one colour. Such a square is a **pixel**, short for "picture element".

So a picture is a table of colours, with rows and columns. A photo from a phone has about 4000 columns and 3000 rows: 12 million colours, with three bytes each.

Two things are different from the drawings before:

- Pixels have **whole** numbers. There's column 3 and column 4, and nothing between them.
- The rows count **downwards**. Row 0 is at the top, as in a book. So `y` grows down, not up.

In memory it's one long list, row after row. To find a pixel, skip all the full rows above it, and then go along:

$$
\text{place in the list} = \text{row} \times \text{width} + \text{column}
$$

In a picture that's 4 wide, column 1 in row 2 is at 2 × 4 + 1 = 9.

## Which pixels?

A true line is endlessly thin and goes *between* pixels all the time. Take one from (0, 0) to (5, 2). For each column, it goes down by 2 / 5 of a pixel:

| Column | True height | Nearest row |
| --- | --- | --- |
| 0 | 0 | 0 |
| 1 | 0.4 | 0 |
| 2 | 0.8 | 1 |
| 3 | 1.2 | 1 |
| 4 | 1.6 | 2 |
| 5 | 2 | 2 |

So: go one column at a time, and take the nearest row. That's a good line already. But there's a way that doesn't need any fractions.

## Paying your debts

Think of the fractions as a **debt**. For each step along, the line should go down by 2/5. You can't go down by 2/5, only by 1. So you write it down: *I owe 2 fifths.*

After the next step you owe 4 fifths. That's more than half a pixel, so it's time to pay: go down by one whole pixel, which is 5 fifths. Now you owe 4 - 5 = -1 fifths. You've paid a little too much, and that's fine, it's taken off the next time.

All the debts are fifths, so you only write down the number above: 0, 2, -1, 1, -2, 0. Whole numbers all the way, and there's never anything to round.

<play-line />

It's called **Bresenham's algorithm**. Jack Bresenham thought of it in 1962, for a pen that could only move in small whole steps. On the computers of that time, fractions were very slow. They're fast today, but the idea is still used everywhere, because it has no rounding errors and always ends exactly at the last pixel.

::: info Steep lines
If the line goes further down than along, one pixel for each column would leave gaps. Then it's the other way round: one pixel for each **row**, and the debt is paid sideways. So always go along the longer side.
:::

## A picture in a file

Most picture files, such as PNG and JPEG, are packed cleverly so that they're small. Packing them takes hundreds of lines. But there's an old and very simple one, **PPM**. It starts with a few words of text, and then come the colours, three bytes for each pixel:

```text
P6
800 800
255
(and then 800 × 800 × 3 = 1,920,000 bytes)
```

`P6` says which kind of file it is, then come the width and the height, and 255 is the largest number for a light. That's all. Many programs can open it. If yours can't, GIMP can, and `magick star.ppm star.png` from ImageMagick turns it into a PNG.

::: tip Try it
Draw a line from (0, 0) to (7, 3) on squared paper, with the debts beside it. Which rows do you get? And how large is a PPM file of 100 × 50 pixels, without the text at the start?
:::

## In the project

A `Picture` is the table. A line may well go over the edge, so `set` quietly leaves out whatever is outside:

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/picture.zig#picture

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/picture.zig#save

The line gives you one pixel after another. `along` is a step on the longer side and `aside` one on the shorter side, and with those two it works in every direction:

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/line.zig#line

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/line.zig#draw

```text
$ zig build run
5 along, 2 down
x  y  owed
0  0  0/5
1  0  2/5
2  1  -1/5
3  1  1/5
4  2  -2/5
5  2  0/5
```

Those are the debts from above. Below, the program paints two lines in your terminal, a flat one and a steep one.

And now a real picture. This saves one with 800 × 800 pixels:

```sh
zig build run -- save star.ppm
```

Open it! There are 300 points on a circle, and each one is joined to the one with twice its number: 1 to 2, 2 to 4, 3 to 6. There's nothing but straight lines in it, and still you'll see a heart.

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/main.zig#star

With `move`, a line turns like the hand of a clock. Watch how its steps wander along:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/main.zig#move

<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/line.zig#test

The last test tries 441 lines in every direction. Each must end where it should, and no pixel may be more than half a pixel from the true line. For that it uses the [cross product](/maths/vectors/10-cross-product), so there isn't a fraction in the test either.

`line.zig` and `picture.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/27-lines-on-pixels`.

::: code-group
<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/line.zig [line.zig]
<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/picture.zig [picture.zig]
<<< @/code/projects/gfx/steps/27-lines-on-pixels/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/drawing/27-lines-on-pixels) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
