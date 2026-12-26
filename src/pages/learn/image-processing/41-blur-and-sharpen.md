---
title: "Blur and sharpen"
description: "Check your understanding of weights that slide over a photo, what happens at the edge, and a blur in two passes."
group: "Image processing"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 41-blur-and-sharpen
competency: "I can blur and sharpen a photo with a small table of weights, and do a wide blur in two quick passes"
---

# Blur and sharpen

**Read first:** [Blur and sharpen](/maths/image-processing/41-blur-and-sharpen) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does an average of nine pixels help against noise?
- [ ] The noisy pixels are left out
- [x] Some are too bright and others too dark, and in a sum that mostly cancels out
- [ ] It makes the photo darker
- [ ] Noise is only at the edges

It's chance, and chance goes both ways. The more you add up, the less of it is left.
:::

::: quiz The weights of a filter add up to 2. What does it do to an even grey area?
- [ ] Nothing
- [ ] It gets noisy
- [ ] It gets softer
- [x] It gets twice as bright

If all pixels are the same, only the sum of the weights matters. For a photo that should stay as bright as it was, it has to be 1.
:::

::: quiz You want to blur a photo and to sharpen it. Which one comes last?
- [x] Sharpening, or it makes the noise stand out as well
- [ ] Blurring, or the photo gets too bright
- [ ] It doesn't matter, the result is the same
- [ ] Neither, one undoes the other

A sharpen filter makes all differences larger, and it can't tell noise from an edge.
:::

::: quiz A bell with 10 pixels to each side. How many pixels are added up for each new one, in two passes?
- [ ] 441
- [ ] 21
- [x] 42
- [ ] 20

21 in the row and 21 in the column. In a single pass it would be 21 · 21 = 441.
:::

## Predict

```zig
// Five pixels in a row, all of them 10, only the middle one is 20.
// The weights are -1, 3, -1.
```

::: quiz What comes out?
- [ ] `10 10 20 10 10`
- [x] `10 0 40 0 10`
- [ ] `10 20 40 20 10`
- [ ] `0 10 60 10 0`

In the middle 3 · 20 - 10 - 10 = 40. Beside it 3 · 10 - 10 - 20 = 0. At both ends, the pixel at the edge counts as its own neighbour: 3 · 10 - 10 - 10 = 10.
:::

## Fix it

```zig
pub fn filter(old: Plane, weights: Weights) void {
    for (old.values, 0..) |*value, i| {
        const x: i32 = @intCast(i % old.width);
        const y: i32 = @intCast(i / old.width);
        value.* = one(old, weights, x, y);
    }
}
```

::: quiz No new plane, so it saves memory. But the blurred photo is smeared down and to the right. Why?
- [ ] `x` and `y` are swapped
- [ ] The weights add up to more than 1
- [x] The neighbours above and on the left have been changed already, and so changed values are added up again
- [ ] The edge is treated the wrong way

A filter has to read the old picture everywhere, and write into a new one.
:::

## Build it

### Exercise

Get rid of specks without making anything soft. Write `median(gpa, plane)`: the new value isn't the average of the nine, but the one in the **middle**, if you sort them by size. A single speck is never in the middle, so it doesn't leave a trace.

Tests first: a single white pixel on black is gone, a straight edge between black and white stays exactly where it is, and one colour stays one colour. Then put white specks into the photo of coins, one pixel in 50, and compare it with `blur`.

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
