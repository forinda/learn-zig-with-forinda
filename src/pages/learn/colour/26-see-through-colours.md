---
title: "See-through colours"
description: "Check your understanding of alpha, the order of layers, fog, and coloured light."
group: "Colour"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 26-see-through-colours
competency: "I can lay see-through colours over each other, and make fog, shadows and nightfall"
---

# See-through colours

**Read first:** [See-through colours](/maths/colour/26-see-through-colours) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A pane has an alpha of 0. What do you see?
- [x] Only what's under it
- [ ] Only the pane
- [ ] Black
- [ ] Half of both

Alpha is how much it hides, and it hides nothing.
:::

::: quiz Two panes lie on white paper, and each hides half. How much of the paper do you see?
- [ ] Nothing
- [ ] Half
- [x] A quarter
- [ ] Three quarters

The lower pane leaves half, and the upper one leaves half of that. The order of the panes doesn't matter for the paper, only for the panes.
:::

::: quiz The fog hides half after 5 km. How much does it hide after 10 km?
- [ ] All of it
- [ ] Half
- [ ] Two thirds
- [x] Three quarters

Half is left after 5 km, and half of that after 10. A quarter is left, so three quarters are hidden. It never gets to all of it.
:::

::: quiz A pure red ball lies under a pure blue lamp. What colour do you see?
- [ ] Purple
- [x] Black
- [ ] Red
- [ ] Blue

The ball only gives back red light, and there isn't any. That's multiplying: 1 × 0 for red, and 0 × 1 for blue.
:::

## Predict

```zig
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
std.debug.print("{f} {f}", .{ over(black, 0.5, white), tint(white, over(black, 0.5, white)) });
```

::: quiz What does it print? (Half the light is 188, or `bc`.)
- [ ] `#808080 #808080`
- [x] `#bcbcbc #bcbcbc`
- [ ] `#bcbcbc #373737`
- [ ] `#bcbcbc #ffffff`

A black pane that hides half leaves half of the white light. And white in a lamp with half the light is the same grey. So you can make a shadow both ways.
:::

## Fix it

```zig
pub fn over(top: Color, cover: f32, under: Color) Color {
    return light.mix(top, under, cover);
}
```

```text
error: 'blend.test.clear air shows what's under it, and a wall doesn't' failed:
       expected 0, found 255
error: 'blend.test.a quarter of red hides a quarter of the blue' failed:
       actual 0.7529423, not within absolute tolerance 0.005 of expected 0.25
```

::: quiz With half, everything looks right, and with a quarter it's the wrong way round. Why?
- [ ] The numbers have to be turned into light first
- [ ] `cover` should go from 0 to 255
- [ ] The test has the colours swapped
- [x] The mix starts at `top`, so at 0 you see only the top colour

It has to start at what's under it: `light.mix(under, top, cover)`. At 0.5 both ways give the same, so a test with only 0.5 would never have found it.
:::

## Build it

### Exercise

A night drive in the terminal. Draw a road through hills in the fog. The hills glide past, the near ones faster than the far ones. Every few seconds it gets dark and light again. At night the headlights come on: a see-through, warm yellow cone in front of the car, and in it the fog is brighter. Let keys make the fog thicker and
thinner. Tests first: something at a distance of 0 has no fog, far things are always foggier than near ones, and with the headlights off, no dot has more light at night than by day.

```sh
zig build test --summary all
```

## Stretch

Paint a flag, or a sunset. The sky goes from dark blue at the top over orange to yellow at the horizon, so you need a mix with more than two colours: a list of colours, each with its place from 0 to 1. Find the two around the place you want and mix them, like the ruler in [A road through points](/maths/motion/21-a-road-through-points). Then let the
sun go down.
