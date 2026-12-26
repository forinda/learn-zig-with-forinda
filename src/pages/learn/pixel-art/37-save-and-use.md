---
title: "Save and use"
description: "Check your understanding of a file format of your own, reading without trust, whole-number sizes, and pixels that touch."
group: "Pixel art"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 60
step: 37-save-and-use
competency: "I can save my drawings in a format of my own, read them back without trusting the file, and use them in a game"
---

# Save and use

**Read first:** [Save and use](/maths/pixel-art/37-save-and-use) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does the file begin with `pixel art 1`?
- [ ] So that the file is easier to find
- [ ] It's the number of frames
- [x] The program sees at once whether it's a drawing at all, and which version of the format
- [ ] Text files need a first line

If the format changes one day, there'll be a `pixel art 2`, and nobody mixes them up.
:::

::: quiz Why is a drawing first written into a second file?
- [x] If something goes wrong halfway, the old drawing is still whole
- [ ] It's faster
- [ ] So that there's always a copy
- [ ] The first one is still open in the editor

Giving a file another name happens at once or not at all. Writing doesn't.
:::

::: quiz You enlarge a drawing 1.5 times. What happens?
- [ ] The colours get paler
- [ ] Each pixel gets one and a half columns
- [ ] The drawing is cut off
- [x] Some pixels get two columns, and others only one

There's no half a column on a screen. So the pixels are no longer equally large, and the drawing looks crooked.
:::

::: quiz When do two sprites touch?
- [ ] When their boxes overlap
- [x] When there's a pixel that's painted in both
- [ ] When their middles are close enough
- [ ] When both are on the same row

In a box around the rider there's a lot of air. With pixels, you only crash if you really hit something.
:::

## Predict

```zig
const text =
    \\pixel art 1
    \\size 3 2
    \\color r #ff0000
    \\rows
    \\r.r
    \\.r.
    \\rrr
;
_ = try Art.parse(arena, text);
```

::: quiz What comes back?
- [ ] A drawing with one frame of three rows
- [ ] A drawing with two frames, and the last row of the second is empty
- [ ] `error.TooManyRows`
- [x] `error.RowsMissing`

A frame has two rows. Three rows are one frame and a half, so something must have got lost.
:::

## Fix it

```zig
for (all.colors, 0..) |*color, i| {
    const x = i % all.width;
    const y = i / all.width;
    const mark = art.film.frame(x / width).marks[y * width + x % width];
    color.* = art.palette.colorOf(mark) orelse paper;
}
```

::: quiz With `times = 1` the exported picture is right. With 2, the program crashes. What's missing?
- [x] `x` and `y` have to be divided by `times`, to get from the large picture to the drawing
- [ ] `all.width` has to be multiplied by `times`
- [ ] `colorOf` doesn't know the enlarged colours
- [ ] The picture needs one more row

Without that, it asks for frames and rows that don't exist. Rounding down does the rest: 0 and 1 both give 0.
:::

## Build it

### Exercise

Your game needs more than one drawing. Let `play` take a second file, for the stones: `play my.art stone.art`. If it has several frames, each stone shows another one. A tree trunk, a puddle, a sleeping dog.

Tests first: a stone with one frame looks the same everywhere, two stones one after the other show two frames, and the size of the stone is used when the rider jumps by itself, also if it's twice as wide.

```sh
zig build test --summary all
```

## Stretch

Sprites for a whole team: write a function that takes a palette and a mark, and returns a palette with another colour for that mark. Then let five riders pass, each in another jersey, and with the [hues](/maths/colour/25-lightness-strength-and-hue) spread evenly round the circle.
