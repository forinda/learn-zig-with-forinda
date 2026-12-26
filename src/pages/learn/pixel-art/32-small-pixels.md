---
title: "Small pixels"
description: "Check your understanding of sprites as text, palettes, the clear mark, and two pixels in one character."
group: "Pixel art"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 32-small-pixels
competency: "I can write small pictures as text, stamp them over a background, and show two pixels in each character of a terminal"
---

# Small pixels

**Read first:** [Small pixels](/maths/pixel-art/32-small-pixels) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz You want the same rider in a green jersey. What do you change?
- [ ] Every `b` in the text
- [x] One colour in the palette
- [ ] Every pixel of the picture after stamping
- [ ] The character `▀`

The text only says "this is the jersey". Which colour that is stands in the palette.
:::

::: quiz What happens at a dot when a sprite is stamped?
- [ ] The pixel turns white
- [ ] The pixel turns black
- [ ] It's mixed with the background, half and half
- [x] Nothing: the pixel keeps the colour it had

That's what makes it the clear mark. The background shows through because nobody touches it.
:::

::: quiz How does one character show two colours?
- [ ] The terminal has two layers of text
- [ ] It switches between them quickly
- [x] `▀` is painted in one colour, and the other is the colour behind it
- [ ] The two colours are mixed

A character always has both. With a space you only see the one behind, and with `▀` you see half of each.
:::

::: quiz A picture is 30 pixels wide and 21 high. How many lines does it take?
- [ ] 10
- [x] 11
- [ ] 21
- [ ] 42

Two rows in each line make 10 lines, and one row is left over. It needs a line of its own, with only the upper half filled.
:::

## Predict

```zig
const two: Palette = .{ .marks = "rw", .colors = &.{ red, white } };
const wrong = Sprite.parse(gpa, two, "rwr\nrw\n");
const other = Sprite.parse(gpa, two, "rwr\nrgr\n");
std.debug.print("{any} {any}", .{ wrong, other });
```

::: quiz What does it print?
- [x] `error.RowsNotEquallyLong error.UnknownMark`
- [ ] `error.UnknownMark error.UnknownMark`
- [ ] `error.RowsNotEquallyLong` and then a sprite with a hole
- [ ] Two sprites

The first has a short second row. In the second one, `g` isn't in the palette.
:::

## Fix it

```zig
for (sprite.marks, 0..) |mark, i| {
    const color = palette.colorOf(mark) orelse palette.colors[0];
```

```text
error: 'sprite.test.you see through what's clear, and what's outside of the picture is left out' failed:
```

::: quiz The rider stands in a red box. What's wrong?
- [ ] The palette's first colour should be white
- [ ] `clear` has to be in the palette
- [x] A mark without a colour means "nothing here", so it has to go on to the next one with `orelse continue`
- [ ] The background has to be painted after the sprite

`colorOf` returns null for a dot. That isn't a missing colour which needs a stand-in, it's the message "leave it alone".
:::

## Build it

### Exercise

Draw a sprite of your own as text: a tree, a heart, a cat, 16 × 16 or smaller. Then write `flipped`, which gives you the same sprite as in a mirror. A rider who turns round is one more line then, and not one more drawing.

Tests first: flipped twice is the same text as before, a sprite that's one pixel wide doesn't change, and the first mark of each row is the last one of the old row. Then let your rider go to the right, and come back to the left.

```sh
zig build test --summary all
```

## Stretch

Sprites for a whole team: write a function that takes a palette and a mark, and returns a palette with another colour for that mark. Then let five riders pass, each in another jersey, and with the [hues](/maths/colour/25-lightness-strength-and-hue) spread evenly round the circle.
