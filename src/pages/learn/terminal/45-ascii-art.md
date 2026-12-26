---
title: "ASCII art"
description: "Check your understanding of letters as greys, tall cells, and a ring made of letters."
group: "Terminal"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 45-ascii-art
competency: "I can draw a photo and a turning shape with letters, bright where there's light"
---

# ASCII art

**Read first:** [ASCII art](/maths/terminal/45-ascii-art) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What makes a letter bright in a dark terminal?
- [ ] That it's a capital
- [ ] Its place in the ASCII table
- [x] How much of its cell it fills
- [ ] That it's wide

The lit part and the dark part mix in your eye, so more ink means more light.
:::

::: quiz Why are there only half as many lines as you'd expect from the photo?
- [x] A cell is about twice as tall as it's wide
- [ ] Every second line stays empty
- [ ] Because of the frame around it
- [ ] To save time

One letter covers a piece of the photo that's twice as tall as it's wide. Otherwise circles would become eggs.
:::

::: quiz You print the picture from a dark terminal on white paper, without changing it. What do you see?
- [ ] The same as in the terminal
- [ ] Nothing
- [ ] It's upside down
- [x] A negative: bright places are dark

On paper, the ink is the shade. So bright places need little of it.
:::

::: quiz Why is the brightest place of the photo always `@`?
- [ ] `@` is the largest letter
- [x] Even the fullest letter only fills a quarter of its cell, so we compare with the brightest place
- [ ] Otherwise it would be a number
- [ ] It's always white

It's the same thought as in Brightness and contrast: use everything there is, from the emptiest letter to the fullest.
:::

## Predict

```zig
const lines = (@as(u64, picture.height) * columns + picture.width) / (2 * picture.width);
```

The photo has 1920 × 1080 pixels, and `columns` is 80.

::: quiz How many lines does it get?
- [ ] 45
- [x] 23
- [ ] 22
- [ ] 40

80 × 1080 / 1920 = 45 squares, and half of it is 22.5. Adding `width` before dividing by `2 * width` adds one half, so it's rounded: 23.
:::

## Fix it

```zig
for (small.colors, 0..) |color, i| {
    const light = photo.brightness(color) / brightest;
    try out.writeByte(letter(light));
    if (i % columns == 0) try out.writeByte('\n');
}
```

```text
error: 'ascii.test.a square has half as many lines as columns' failed:
======== instead found this: =========
 ⏎
   @@@@ ⏎
   @@@@ ⏎
```

::: quiz The first line has only one letter, and all others are shifted. Why?
- [ ] `letter` returns the wrong one
- [ ] `columns` is too small
- [x] `i` counts from 0, and `0 % columns` is 0, so the line ends after the first letter
- [ ] `writeByte` doesn't write spaces

Count from 1, as in the project, or ask for `i % columns == columns - 1`.
:::

## Build it

### Exercise

Letters don't only have ink, they also have a **shape**. `|`, `/`, `-` and `\` are little lines. Take [the edges](/maths/image-processing/42-edges) of a photo, and draw each with the letter that runs in its direction. Everywhere else, keep the letters by ink.

Remember: the arrow of an edge points *across* it. And in a photo, `y` grows downwards.

Tests first: a picture that's white on the right half gives a column of `|`, one that's white below gives a row of `-`, and a white corner at the bottom right, cut off slantwise, gives `/`.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
