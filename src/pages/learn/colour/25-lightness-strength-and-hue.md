---
title: "Lightness, strength and hue"
description: "Check your understanding of OKLCH: hue as an angle, strength as a distance, shades, palettes, and colours that don't fit on a screen."
group: "Colour"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 25-lightness-strength-and-hue
competency: "I can describe colours by lightness, strength and hue, and build shades and palettes from them"
---

# Lightness, strength and hue

**Read first:** [Lightness, strength and hue](/maths/colour/25-lightness-strength-and-hue) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why is a hue an angle?
- [ ] Because colours are round
- [ ] Because there are 360 colours
- [x] Because the hues go round in a circle and come back to where they started
- [ ] Because degrees are easier than bytes

After purple comes red again. A number that goes from little to much couldn't do that.
:::

::: quiz You want the shadow of an orange wall. What do you change?
- [x] The lightness
- [ ] The hue
- [ ] Only the red number
- [ ] All three by the same amount

It's the same colour, only darker. If you make it dark enough, you'll call it brown.
:::

::: quiz A colour has a strength of 0. What can you say about its hue?
- [ ] It's red
- [ ] It's 180
- [ ] It's the same as the lightness
- [x] It doesn't matter: it's a grey

It's right in the middle of the circle, and there every direction leads to the same place.
:::

::: quiz A colour is too strong for the screen. What's the best way out?
- [ ] Cut every number off at 0 and 255
- [x] Take away strength until it fits
- [ ] Make it darker until it's black
- [ ] Take the nearest grey

It stays as light as you wanted and keeps its hue. Cutting off can change the hue.
:::

## Predict

```zig
for (0..4) |i| {
    const tone: Tone = .{ .lightness = 0.7, .strength = 0.1, .hue = @floatFromInt(30 + i * 90) };
    std.debug.print("{d:.0} ", .{Tone.of(tone.toColor()).hue});
}
```

::: quiz What does it print, more or less?
- [ ] `30 30 30 30`
- [x] `30 120 210 300`
- [ ] `0 90 180 270`
- [ ] `30 120 210 390`

A quarter of the circle further each time, there and back. It may be off by one, because a colour only has whole numbers.
:::

## Fix it

```zig
const place = circle.pointAt(middle, tone.strength, tone.hue);
```

```text
error: 'hue.test.there and back' failed:
       expected 0, found 11
error: 'hue.test.too strong: it keeps its lightness and hue' failed:
       actual 299.2655, not within absolute tolerance 2 of expected 200
```

::: quiz The hue goes in as 200 and comes back as 299. What's wrong?
- [ ] The strength should be the angle
- [ ] The two matrices are swapped
- [x] The hue is in degrees, and `pointAt` wants radians
- [ ] A hue can't be more than 180

200 radians is about 32 times round the circle and a bit more. Use `angle.radians(tone.hue)`. The type is `f32` both times, so the compiler can't help you. A test that goes there and back can.
:::

## Build it

### Exercise

A palette maker for your terminal. Move through the three numbers with the arrow keys, and see at once: the colour, its `#rrggbb`, five shades, and four partners round the circle. Show "too strong for a screen" when it doesn't fit. Below, write a line of text in the colour on white and on black, and say which one is easier to
read. Tests first: the shades get darker in even steps, the partners are equally light, and the difference in lightness decides about the text.

```sh
zig build test --summary all
```

## Stretch

Paint a flag, or a sunset. The sky goes from dark blue at the top over orange to yellow at the horizon, so you need a mix with more than two colours: a list of colours, each with its place from 0 to 1. Find the two around the place you want and mix them, like the ruler in [A road through points](/maths/motion/21-a-road-through-points). Then let the
sun go down.
