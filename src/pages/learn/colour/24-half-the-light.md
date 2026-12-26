---
title: "Half the light"
description: "Check your understanding of gamma: why 128 isn't half the light, how to convert there and back, and when to mix in light."
group: "Colour"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 24-half-the-light
competency: "I can mix colours by their light, and tell when to work with light and when with numbers"
---

# Half the light

**Read first:** [Half the light](/maths/colour/24-half-the-light) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz About how much of the light of 255 does 128 give?
- [ ] Half
- [x] A fifth
- [ ] Three quarters
- [ ] A hundredth

It's 22 %. Half the light is 188.
:::

::: quiz Why aren't the numbers spread evenly over the light?
- [ ] Old screens couldn't do it, and there's no other reason to keep it
- [ ] It makes files smaller
- [x] Your eyes notice small differences in the dark, and hardly any in the light
- [ ] Even numbers would need more electricity

With only 256 numbers, they're put where you'd see the steps. Old screens did happen to behave in nearly the same way.
:::

::: quiz You want to blur a photo. What's the right order?
- [ ] Average, then turn into light
- [x] Turn into light, average, turn back into numbers
- [ ] Turn into numbers, average, turn into light
- [ ] Average, and make it a bit brighter at the end

In a real blur, light from places next to each other falls on the same spot. So it's the light that has to be averaged.
:::

::: quiz You're drawing a scale of ten greys, and the steps should look even. What do you use?
- [x] Equal steps of the numbers
- [ ] Equal steps of light
- [ ] Only numbers below 128
- [ ] It makes no difference

The numbers were made to fit your eyes. With equal steps of light, most of the greys would look nearly white.
:::

## Predict

```zig
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
std.debug.print("{f} {f}", .{ black.mix(white, 0.5), light.mix(black, white, 0.5) });
```

::: quiz What does it print? (188 is `bc` in hexadecimal.)
- [ ] `#808080 #808080`
- [ ] `#bcbcbc #808080`
- [x] `#808080 #bcbcbc`
- [ ] `#808080 #373737`

The first one is halfway between the numbers. The second one is half the light, so 188 for each.
:::

## Fix it

```zig
fn mixOne(a: u8, b: u8, t: f32) u8 {
    return @intFromFloat(@round(ease.mix(amount(a), amount(b), t) * 255));
}
```

```text
error: 'light.test.halfway between red and green, both give half of their light' failed:
       expected 188, found 128
```

::: quiz It turns the numbers into light and mixes them. What's missing?
- [ ] The mix should use 0.5 and not `t`
- [ ] `amount` has to be called twice
- [ ] It has to be multiplied by 256
- [x] The way back: the result is light, and it's stored as if it were a number

Half the light times 255 is 128, but the number for it is 188. Use `numberFor`. With this bug, even `t` = 0 changes a colour: 128 would come back as 55.
:::

## Build it

### Exercise

Make a picture smaller. Write a picture of 64 × 64 dots with a fine pattern of black and white squares, each one dot large, and a coloured circle in the middle. Then shrink it to 32 × 32 twice, once by averaging the numbers and once by averaging the light, and paint both in your terminal, side by side.
Tests first: a picture of a single colour stays exactly as it is, and the pattern of squares becomes 188 and not 128.

```sh
zig build test --summary all
```

## Stretch

Paint a flag, or a sunset. The sky goes from dark blue at the top over orange to yellow at the horizon, so you need a mix with more than two colours: a list of colours, each with its place from 0 to 1. Find the two around the place you want and mix them, like the ruler in [A road through points](/maths/motion/21-a-road-through-points). Then let the
sun go down.
