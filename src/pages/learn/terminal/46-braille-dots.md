---
title: "Braille dots"
description: "Check your understanding of eight dots as eight bits, and of a curve made by two waves."
group: "Terminal"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 46-braille-dots
competency: "I can draw thin lines and photos in a terminal, with eight dots in each character"
---

# Braille dots

**Read first:** [Braille dots](/maths/terminal/46-braille-dots) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz How many patterns are there with eight dots?
- [ ] 8
- [ ] 16
- [ ] 64
- [x] 256

Each dot is on or off: 2 × 2 × 2 × 2 × 2 × 2 × 2 × 2 = 256. One byte.
:::

::: quiz How do you find the character for a pattern?
- [x] Add the pattern to `0x2800`
- [ ] Look it up in a table
- [ ] Count its dots
- [ ] Try them until one fits

They stand in order of their patterns. So an addition is enough.
:::

::: quiz Why are the bits of the bottom row 64 and 128, and not 8 and 128?
- [ ] They're the most important ones
- [ ] So that numbers can't be negative
- [x] There were only six dots at first, and the bottom row was added later
- [ ] Because of the order in which a terminal draws them

The first six kept their numbers, and the new ones got the next two.
:::

::: quiz When is `▀` the better choice, even though it only has two pixels?
- [ ] For thin lines
- [x] For pictures with many colours
- [ ] For circles
- [ ] For text files without any colour

It shows two colours in each character. With braille, all eight dots have the same one.
:::

## Predict

```zig
const dots: Dots = try .init(gpa, 2, 1);
dots.set(.{ .x = 0, .y = 0 });
dots.set(.{ .x = 2, .y = 0 });
dots.set(.{ .x = 2, .y = 3 });
std.debug.print("{d} {d}\n", .{ dots.cells[0], dots.cells[1] });
```

::: quiz What does it print?
- [ ] `1 129`
- [x] `1 65`
- [ ] `9 64`
- [ ] `1 9`

Column 2 is the left one in the second character. Its top dot is worth 1, and its bottom dot 64.
:::

## Fix it

```zig
dots.cells[row / 4 * dots.columns + column / 2] = bit(column % 2, row % 4);
```

```text
error: 'dots.test.a slanted line over four characters, and dots outside' failed:
====== expected this output: =========
⠑⢄⠀⠀
⠀⠀⠑⢄
======== instead found this: =========
⠐⢀⠀⠀
⠀⠀⠐⢀
```

::: quiz Where two dots are in the same character, one is missing. What's wrong?
- [ ] `bit` gives the wrong number
- [ ] It should be `row / 8`
- [ ] The line skips every second dot
- [x] `=` throws away the dots that are already there. It has to be `|=`

`|=` turns one bit on and leaves the other seven alone.
:::

## Build it

### Exercise

Draw a curve of your own: a list of numbers, over the whole width, with the smallest at the bottom and the largest at the top. That's already the heart of the charts we'll build soon.

Tests first: with rising numbers, the line begins at the bottom left and ends at the top right. If all numbers are equal, it's a straight line across the middle, and not a division by zero. And an empty list draws nothing.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
