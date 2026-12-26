---
title: "Sine and cosine"
description: "Check your understanding of sine and cosine as a point on a circle, values worked out by hand, their squares, and points on any circle."
group: "Angles"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 03-sine-and-cosine
competency: "I can place a point on a circle with sine and cosine"
---

# Sine and cosine

**Read first:** [Sine and cosine](/maths/angles/03-sine-and-cosine) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz On a circle with a radius of 1, what is the sine of an angle?
- [ ] The length of the arc
- [x] How far up the point is
- [ ] How far across the point is
- [ ] The slope of the circle

Across is the cosine. Up is the sine.
:::

::: quiz For which angle are the sine and the cosine equal?
- [ ] 30 degrees
- [x] 45 degrees
- [ ] 60 degrees
- [ ] 90 degrees

Halfway between right and up, across and up are the same: both 0.707.
:::

::: quiz The cosine of some angle is 0.6, and the point is above the middle. What is its sine?
- [ ] 0.4
- [ ] 0.6
- [x] 0.8
- [ ] There's no way to know

Their squares add up to 1: 1 - 0.36 = 0.64, and the square root is 0.8. They don't add up to 1 themselves.
:::

::: quiz Why does `Canvas.plot` subtract `y` instead of adding it?
- [ ] Sine is negative
- [x] Rows are counted from the top down, and `y` goes up
- [ ] To keep the point inside the picture
- [ ] Characters are taller than they are wide

Forget it, and the picture is upside down. Pixels in an image are usually counted the same way.
:::

## Predict

```zig
const p = pointAt(.{ .x = 2, .y = 0 }, 3, radians(90));
```

::: quiz Where is `p`, apart from a tiny rounding error?
- [ ] 5, 0
- [ ] 3, 0
- [x] 2, 3
- [ ] 2, 1

A quarter turn is straight up: 0 across and 3 up from the middle, which is at 2, 0.
:::

## Fix it

```zig
const up = pointAt(hub, 1, 90);
try std.testing.expectApproxEqAbs(0, up.x, 0.0001);
```

```text
error: 'circle.test.a quarter turn is straight up, and half a turn straight left' failed:
       actual -0.44807363, not within absolute tolerance 0.0001 of expected 0
```

::: quiz It compiles, but the point is in the wrong place. What's wrong?
- [ ] The tolerance is too small
- [ ] `@cos` and `@sin` are the wrong way round
- [x] 90 is in degrees, and `pointAt` takes radians
- [ ] `hub` isn't at 0, 0

90 radians is more than 14 whole turns, and ends up somewhere else. Write `angle.radians(90)`.
:::

## Build it

### Exercise

A clock. Draw the rim, then two hands for a time you choose, such as 10:10. 12 is at the top and hands go clockwise, but
`pointAt` starts at the right and goes the other way, so you need a function from minutes to an angle. Tests first: 12
points up, 3 points right, and 6 points down. (The hour hand moves between the hours, too.)

```sh
zig build test --summary all
```

## Stretch

Let the wheel roll. Redraw the canvas about 20 times a second (the [game loop](/guide/terminal-game/37-the-game-loop)
shows how), and each time turn the spokes by the distance moved divided by the radius, from
[Radians](/maths/angles/02-radians). Which way must the angle change for a wheel that rolls to the right?
