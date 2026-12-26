---
title: "Adding angles"
description: "Check your understanding of turning points and drawings, the formulas for a sum of angles, pivots, and errors that pile up."
group: "Angles"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 06-adding-angles
competency: "I can turn a whole drawing by any angle, round any point"
---

# Adding angles

**Read first:** [Adding angles](/maths/angles/06-adding-angles) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Paper with a point at 3, 1 is turned. What stays the same?
- [ ] The point's x and y
- [x] The point is 3 of the "across" arrow and 1 of the "up" arrow
- [ ] The point's angle
- [ ] The place of the two arrows

The arrows turn along with the point, so the recipe on the paper doesn't change. Only where the arrows end up does.
:::

::: quiz Where does the arrow "one up" end after a turn by `b`?
- [ ] cos(b), sin(b)
- [ ] sin(b), cos(b)
- [x] -sin(b), cos(b)
- [ ] cos(b), -sin(b)

It leans to the left at first, where x is negative. The first answer is where "one across" goes.
:::

::: quiz What is cos(a + b)?
- [ ] cos(a) + cos(b)
- [ ] cos(a) × cos(b)
- [ ] sin(a) × cos(b) + cos(a) × sin(b)
- [x] cos(a) × cos(b) - sin(a) × sin(b)

It's the new x of a point at angle a, turned by b. The third is the sine of the sum.
:::

::: quiz A ship should spin all day. What do you keep from frame to frame?
- [ ] Its corners as they are now, and turn them a little more
- [x] Its corners as drawn, and the angle so far
- [ ] The picture
- [ ] Only the sine and the cosine

Turning the last answer again and again piles up rounding errors. From the original, each picture has the error of a single turn.
:::

## Predict

```zig
const p = turnedAround(.{ .x = 5, .y = 2 }, .{ .x = 3, .y = 2 }, angle.radians(90));
```

::: quiz Where is `p`, apart from a tiny rounding error?
- [ ] -2, 5
- [ ] 3, 2
- [x] 3, 4
- [ ] 5, 4

The point is 2 to the right of the pivot. After a quarter turn it's 2 above it.
:::

## Fix it

```zig
pub fn turned(p: Point, a: f32) Point {
    var t = p;
    t.x = t.x * @cos(a) - t.y * @sin(a);
    t.y = t.x * @sin(a) + t.y * @cos(a);
    return t;
}
```

```text
error: 'turn.test.a quarter turn takes right to up, and up to left' failed:
       actual -0.00000004371139, not within absolute tolerance 0.0001 of expected 1
```

::: quiz Turning right by a quarter should end at up, but the height is 0. What's wrong?
- [ ] The minus belongs in the second line
- [ ] The angle is in degrees
- [x] The second line uses the new x, and it needs the old one
- [ ] `@sin` and `@cos` are the wrong way round

After the first line `t.x` is about 0, so the second multiplies 0. Read from `p`, which doesn't change, and write to `t`.
:::

## Build it

### Exercise

Asteroids. Keep three ships, each with a place, an angle and a turning speed, and draw them all in one picture: turn the corners
and then add the place. Give one ship a small gun that sits at its tip and turns on its own, round the tip, while the ship turns
too. Tests first: a ship with angle 0 is only moved, the gun's base is always at the tip, and the tip is always as far from the
ship's middle.

```sh
zig build test --summary all
```

## Stretch

Let the wheel roll. Take the wheel from [Sine and cosine](/maths/angles/03-sine-and-cosine) and redraw it 30 times a second. Turn
the spokes by the distance moved divided by the radius, from [Radians](/maths/angles/02-radians). Which way must the angle change
for a wheel that rolls to the right? Then put it on the sea from [Waves](/maths/angles/05-waves): the hub goes up and down with the
wave under it. Last, build a bike from two wheels and a frame, and turn it so that both wheels touch the water. Which function
from this stage gives you that angle?
