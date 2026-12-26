---
title: "Waves"
description: "Check your understanding of the height, rate and start of a wave, pulsing between two values, and ripples."
group: "Angles"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-waves
competency: "I can make things bob, pulse and ripple with a wave"
---

# Waves

**Read first:** [Waves](/maths/angles/05-waves) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A wave has a rate of 4. How long does one wave last?
- [ ] 4 seconds
- [ ] 2 seconds
- [x] A quarter of a second
- [ ] It depends on the height

The rate is how many fit in a second. Four fit, so each lasts 1 / 4 of one.
:::

::: quiz Which start makes a wave begin at its highest point?
- [ ] 0
- [x] A quarter turn, π / 2
- [ ] Half a turn, π
- [ ] A whole turn, 2π

The sine is 1 at 90 degrees. Half a turn starts in the middle, on the way down.
:::

::: quiz A row of lamps should show a ripple. What is different from lamp to lamp?
- [ ] The height
- [ ] The rate
- [x] The start
- [ ] The time

All do the same thing, each a little later. With different rates they'd soon be out of step everywhere.
:::

::: quiz You change the rate of a pulsing light from 1 to 1.5 in the middle of a game, and it jumps. Why?
- [ ] A sine can't have a rate that isn't whole
- [x] The new rate counts from 0 seconds, as if it had always been 1.5
- [ ] The height changes with the rate
- [ ] The frames take too long

`rate × t` changes for all the time that has passed. Keep the angle, and add `2π × rate × frame_seconds` in each frame.
:::

## Predict

```zig
const w: Wave = .{ .height = 10, .rate = 1 };
std.debug.print("{d:.0}\n", .{between(0, 50, w.at(0.25) / 10)});
```

::: quiz What does it print?
- [ ] 0
- [ ] 10
- [ ] 25
- [x] 50

After a quarter of a second a wave with a rate of 1 is at its top, 10. Divided by 10 that's a sine of 1, which `between`
takes to the high end.
:::

## Fix it

```zig
pub fn at(wave: Wave, seconds: f32) f32 {
    return wave.height * @sin(wave.rate * seconds + wave.start);
}
```

```text
error: 'wave.test.a wave repeats after 1 / rate seconds' failed:
       actual 2.7278922, not within absolute tolerance 0.0001 of expected 2.5244129
```

::: quiz The wave is smooth, but far too slow. What's missing?
- [ ] The start should be in degrees
- [ ] `seconds` should be whole
- [x] A factor of 2π, so that one wave is a whole turn
- [ ] The height should be inside the sine

Without it the angle grows by only 1 radian a second at a rate of 1, and a whole turn takes 6.28 seconds.
:::

## Build it

### Exercise

A "working…" light. Print a row of ten dots, redrawn in place 30 times a second for 5 seconds, and let brightness run through them
from left to right. The terminal has 24 greys, from 232 (almost black) to 255 (almost white): `\x1b[38;5;240m` sets one, and
`\x1b[0m` goes back to normal. Write `grey(dot, seconds)`, which uses `between`, and test it first: always from 232 to
255, back to the same grey after one wave, and a dot does what its left neighbour did a moment before.

```sh
zig build test --summary all
```

## Stretch

Let the wheel roll. Take the wheel from [Sine and cosine](/maths/angles/03-sine-and-cosine) and redraw it 30 times a second. Turn
the spokes by the distance moved divided by the radius, from [Radians](/maths/angles/02-radians). Which way must the angle
change for a wheel that rolls to the right? Then put it on the sea: the hub goes up and down with the wave under it.
