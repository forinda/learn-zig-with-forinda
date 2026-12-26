---
title: "What a colour is"
description: "Check your understanding of red, green and blue light, hexadecimal colours, the cube of colours, and mixing."
group: "Colour"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 23-what-a-colour-is
competency: "I can read, write and mix colours as three numbers, and show them in a terminal"
---

# What a colour is

**Read first:** [What a colour is](/maths/colour/23-what-a-colour-is) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Red and green light fall on the same spot. What do you see?
- [ ] Brown
- [x] Yellow
- [ ] Blue
- [ ] Black

Lights add up, so it gets brighter. Brown is what you'd get with paint, which takes light away.
:::

::: quiz What is `#0080ff`?
- [ ] No red, all the green, half of the blue number
- [ ] An orange
- [x] No red, about half of the green number, all the blue
- [ ] A grey

`00` is 0, `80` is 8 × 16 = 128, and `ff` is 255. The order is always red, green, blue.
:::

::: quiz Where in the cube of colours are the greys?
- [x] On the straight line from black to white
- [ ] In the corners
- [ ] On the side where blue is 0
- [ ] There are none

A grey has three equal numbers, and those places lie on the line from (0, 0, 0) to (255, 255, 255).
:::

::: quiz Your program has ended, and the terminal still writes on an orange background. What was forgotten?
- [ ] To clear the screen
- [ ] To flush the output
- [ ] The number 48
- [x] `\x1b[0m`, back to normal

The terminal keeps a colour until it's told to stop. It doesn't care which program asked for it.
:::

## Predict

```zig
const a: Color = .{ .r = 200, .g = 0, .b = 100 };
const b: Color = .{ .r = 100, .g = 50, .b = 100 };
std.debug.print("{f} {f}", .{ a.plus(b), a.mix(b, 0.5) });
```

::: quiz What does it print?
- [ ] `#2c32c8 #961964`
- [x] `#ff32c8 #961964`
- [ ] `#ff32c8 #643264`
- [ ] It crashes, because 300 doesn't fit in a byte

200 + 100 stops at 255, which is `ff`. 50 is `32` and 200 is `c8`. The mix is (150, 25, 100): `96`, `19` and `64`.
:::

## Fix it

```zig
pub fn plus(a: Color, b: Color) Color {
    return .{ .r = a.r + b.r, .g = a.g + b.g, .b = a.b + b.b };
}
```

```text
error: 'color.test.red and green light make yellow, and full stays full' terminated with signal ABRT with stderr:
       thread 870056 panic: integer overflow
```

::: quiz Red plus green works, and orange plus green crashes. Why?
- [ ] Orange isn't a real light
- [ ] The colours have to be mixed first
- [x] Both have green in them, and 128 + 255 is more than a byte can hold
- [ ] The result has to be a `Color` pointer

With red and green, each light is only in one of the two, so nothing gets above 255. Use `+|`, which stops at the largest number.
:::

## Build it

### Exercise

A colour finder. You type a colour like `#7a4b2c`, and the program shows a patch of it, its three numbers, and the nearest name from a list of about twenty that you've written yourself. "Nearest" is the smallest distance in the cube. Below that, show five steps to black and five to white. Tests first: each colour in the list finds
itself, `#fe0101` is red, and a wrong text gets a friendly message and not a crash.

```sh
zig build test --summary all
```

## Stretch

Paint a flag, or a sunset. The sky goes from dark blue at the top over orange to yellow at the horizon, so you need a mix with more than two colours: a list of colours, each with its place from 0 to 1. Find the two around the place you want and mix them, like the ruler in [A road through points](/maths/motion/21-a-road-through-points). Then let the
sun go down.
