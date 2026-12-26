---
title: "Pictures from files"
description: "Check your understanding of reading a picture, cutting, flipping and turning it, and a grey that looks right."
group: "Image processing"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 38-pictures-from-files
competency: "I can read a photo from a file, cut, flip and turn it, and make it grey the way eyes see it"
---

# Pictures from files

**Read first:** [Pictures from files](/maths/image-processing/38-pictures-from-files) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A picture is 100 pixels wide. Where in the list is the pixel at column 7 and row 2?
- [ ] 702
- [ ] 107
- [x] 207
- [ ] 209

2 · 100 + 7. Two whole rows come before it, and then seven pixels.
:::

::: quiz You turn a picture. Why start from the new pixels, and ask each for its old one?
- [x] Each new pixel is filled exactly once, and there are no holes
- [ ] The new picture is smaller
- [ ] The old picture may not be read twice
- [ ] It works only that way round for grey pictures

Later, when pictures get larger or are turned by an odd angle, the other way round would leave holes.
:::

::: quiz Why isn't grey just the middle of red, green and blue?
- [ ] The sum could be more than 255
- [ ] A file has no room for it
- [ ] Red comes first in the file
- [x] For your eyes, green is much brighter than blue

Pure blue has the same plain middle as pure green, but it looks nearly black beside it.
:::

::: quiz Why does the photo of coins have noise and a lamp on one side?
- [ ] So that the file gets larger
- [x] Real photos are like that, and what only works on a clean picture isn't worth much
- [ ] Without noise, it couldn't be saved
- [ ] So that it's another photo each time

It's the same each time, by the way. So a test can rely on it.
:::

## Predict

```zig
// A picture of 3 x 2 pixels:
//   a b c
//   d e f
const turned = try turn(gpa, picture);
```

::: quiz What's in the first row of the new picture?
- [ ] `c f`
- [ ] `a d`
- [x] `d a`
- [ ] `f e d`

A quarter turn to the right. The first column, read from the bottom up, becomes the first row.
:::

## Fix it

```zig
const pixels = width * height;
if (bytes.len < i or bytes.len - i < 3 * pixels) return error.PixelsMissing;
const picture: Picture = try .init(gpa, width, height, black);
```

::: quiz A friend sends you a file of 30 bytes that crashes your program. It says it's 2,000,000,000 × 2,000,000,000 pixels. What went wrong?
- [ ] The file is too short, and nobody checked
- [x] `width * height` doesn't fit into the number. The size has to be checked first, with a larger type
- [ ] PPM files can't be that large
- [ ] `3 * pixels` should be `4 * pixels`

The check for missing pixels comes too late, because the sum before it already goes over. So first `@as(u64, width) * height > most`.
:::

## Build it

### Exercise

A frame for your photo. Write `frame(gpa, picture, border, color)`, which gives back a new picture with a border of that many pixels on all sides. Then make it look like an old photo print: the border at the bottom is three times as wide.

Tests first: the size of the new picture, all four corners have the colour of the border, and cutting the border off again with `crop` gives the picture from before.

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
