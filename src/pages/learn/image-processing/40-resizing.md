---
title: "Resizing"
description: "Check your understanding of where a new pixel lies, mixing four neighbours, and averaging what's covered."
group: "Image processing"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 40-resizing
competency: "I can make a photo larger without squares, and smaller without patterns that aren't in it"
---

# Resizing

**Read first:** [Resizing](/maths/image-processing/40-resizing) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz You make a striped shirt smaller, and wide stripes appear that aren't on the shirt. Why?
- [x] Only some pixels were looked at, and they happen to hit the dark stripes in one place and the light ones in another
- [ ] The photo had noise
- [ ] The colours were averaged as numbers and not as light
- [ ] The new picture isn't as high as it's wide

Looking only now and then gives you patterns that aren't there. Averaging leaves nobody out.
:::

::: quiz Mixing the four neighbours makes a photo larger without squares. Does it also make it sharper?
- [ ] Yes, there are more pixels now
- [ ] Yes, but only in light
- [x] No, it only fills the gaps, and nothing new is known about the coin
- [ ] No, it even loses pixels

A sharp large photo from a small one is always partly invented.
:::

::: quiz What are the two halves in `(i + 0.5) * each - 0.5` for?
- [ ] They round to the nearest whole number
- [ ] They keep the picture from getting too large
- [ ] They're a small correction for `f32`
- [x] A pixel is a small square, and its middle is half a pixel from its edge

Without them, the picture moves a little to one side, and further each time you resize it.
:::

::: quiz Black and white stripes get so small that they become one grey. Which number does it have, if you average the light?
- [ ] 128
- [x] 188
- [ ] 255
- [ ] 64

Half the light is the number 188. With 128 the shirt would get darker the smaller you make it.
:::

## Predict

```zig
// Four grey pixels in a row: 0, 0, 255, 255. Then two and then eight in the row.
const two = try average(gpa, picture, 2, 1);
const eight = try between(gpa, picture, 8, 1);
```

::: quiz What comes out?
- [ ] `two` is 188 and 188, and `eight` has only black and white
- [ ] `two` is 0 and 255, and `eight` has only black and white
- [x] `two` is 0 and 255, and in the middle of `eight` there are two greys
- [ ] `two` is 0 and 255, and all of `eight` is grey, except for the ends

The two new pixels cover two equal ones each. In the row of eight, only the two in the middle lie between a black and a white one.
:::

## Fix it

```zig
fn at(place: f32, count: u31) Pair {
    const a: usize = @intFromFloat(place);
    return .{ .a = a, .b = a + 1, .part = place - @floor(place) };
}
```

::: quiz The inside of the picture is fine. But for the first and the last column, the program crashes. Why?
- [ ] `part` is more than 1 there
- [x] At the first column `place` is less than 0, and at the last there's no neighbour `a + 1`
- [ ] The first column has no middle
- [ ] `@floor` can't be used at 0

New pixel 0 lies at 0.5 · 0.4 - 0.5 = -0.3. So hold the place between the first and the last middle, and the neighbour within the picture.
:::

## Build it

### Exercise

A camera that glides. Write `zoom(gpa, picture, x, y, wide, size)`: the piece around the place `x`, `y`, where all three may be fractions, as a picture of `size` pixels. With `crop` a slow zoom jerks, because it can only move by whole pixels. Compare the two.

Tests first: the whole picture at the same size is the same picture, a piece half a pixel further to the right mixes two neighbours half and half, and a place outside of the picture gives the colour at the edge.

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
