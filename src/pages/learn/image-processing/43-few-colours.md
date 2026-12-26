---
title: "Few colours"
description: "Check your understanding of passing on what's missing, and of colours that look for the middle of a heap."
group: "Image processing"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 43-few-colours
competency: "I can show a photo with only a few colours, and let the program find out which ones it needs"
---

# Few colours

**Read first:** [Few colours](/maths/image-processing/43-few-colours) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A pixel wants 0.3 of the light, and gets white. What's passed on?
- [ ] 0.3
- [ ] 0.7
- [x] -0.7
- [ ] Nothing, white is enough

It got 1 and only wanted 0.3, so there's 0.7 too much. The neighbours have to save that.
:::

::: quiz Why do the four parts add up to 16 sixteenths?
- [x] Everything that's missing is passed on, so the light is right on average
- [ ] There are 16 neighbours
- [ ] So that it can be computed with whole numbers
- [ ] So that the photo gets brighter

With less, a part would be lost, and with more, the mistakes would grow from pixel to pixel.
:::

::: quiz Why not simply take the most frequent colours for the palette?
- [ ] Counting takes too long
- [ ] They're always too dark
- [ ] A photo has too many colours for that
- [x] They'd nearly all come from the largest surface, and the coins would get none

The table has thousands of nearly equal greens. One for all of them is enough.
:::

::: quiz In k-means, each round has two halves. What are they?
- [ ] Choose the furthest colour, and remove the closest one
- [x] Each dot goes to its nearest colour, and each colour moves to the middle of its dots
- [ ] Blur, and then sharpen
- [ ] Sort the dots, and cut them into equal parts

Each half makes it a little better, or leaves it as it is. So at some point nothing moves any more.
:::

## Predict

Five dots on a line, 1, 2, 3, 10 and 12, and two middles that begin at 1 and at 2.

::: quiz Where are the middles after the **first** round?
- [ ] 2 and 11
- [ ] 1 and 2
- [x] 1 and 6.75
- [ ] 1.5 and 8

Only the 1 is closest to 1. The other four go to 2, and their middle is (2 + 3 + 10 + 12) / 4 = 6.75. In the next round, 2 and 3 change sides, and then it's 2 and 11.
:::

## Fix it

```zig
w.* = std.math.clamp(light.amount(n) + some, 0, 1);
```

```text
error: 'few.test.an even grey of black and white gives the same light' failed:
       actual 0.072753906, not within absolute tolerance 0.02 of expected 0.0451862
```

::: quiz This looks careful: light is never less than 0 or more than 1. But dark surfaces get too bright. Why?
- [ ] `amount` gives numbers and not light
- [ ] The parts add up to more than 16
- [x] After a white pixel, the neighbours have a debt. Set to 0, it's forgotten, and the next white pixel comes too early
- [ ] The clamp rounds upwards

What a pixel wants is only a sum on paper, so it may well be less than 0. Only the colour it gets has to be a real one.
:::

## Build it

### Exercise

Turn a photo into pixel art for your editor. Resize it to 24 × 16, choose eight colours, and write it as a `.art` file with [the format from Save and use](/maths/pixel-art/37-save-and-use#a-file-you-can-read). Then open it with `draw`, and clean it up by hand.

Tests first: the file can be read back with `Art.parse`, no colour in it is used by nobody, and a photo with three colours gives a palette in which all three occur.

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
