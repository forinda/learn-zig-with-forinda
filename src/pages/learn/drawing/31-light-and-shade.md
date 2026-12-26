---
title: "Light and shade"
description: "Check your understanding of light on a surface, the light from around, normals, and flat sides that look round."
group: "Drawing"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 31-light-and-shade
competency: "I can light a scene: how bright each surface is, from the way it faces, and flat triangles that look round"
---

# Light and shade

**Read first:** [Light and shade](/maths/drawing/31-light-and-shade) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz The arrow out of a surface and the arrow to the sun have a dot product of -0.4. Both are 1 long. How much sunlight does it get?
- [ ] -0.4
- [ ] 0.4
- [x] None
- [ ] 0.6

Below 0 it faces away from the sun. It still gets the light from around.
:::

::: quiz Why is the ground darker in the evening, apart from the sun's colour?
- [ ] The sun is further away
- [x] The rays come in flat, so the same light is spread over more ground
- [ ] The light from around gets stronger
- [ ] The ground faces another way

The way the ground faces hasn't changed. The way to the sun has, and with it the angle between the two.
:::

::: quiz The ground rises to the right. Which way does the arrow out of it lean?
- [ ] To the right
- [ ] It points straight up
- [ ] Ahead
- [x] To the left

It's square to the ground. If the ground rises by `a` for each metre to the right, the arrow goes `-a` to the right.
:::

::: quiz A pine has 8 flat sides, and still it looks round. What makes it so?
- [x] The arrows at its corners are those of a round one, and the colours run into each other
- [ ] The fog hides its edges
- [ ] There are more than 8 sides when it's near
- [ ] The depth picture rounds it off

Only the light is round. Look at its foot, and you can count the sides.
:::

## Predict

```zig
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const lamp: Lamp = .{ .way = .{ 0, 1, 0 }, .color = white, .around = .{ .r = 0, .g = 0, .b = 0 } };
const wall = lamp.on(.{ .r = 200, .g = 100, .b = 50 }, .{ 1, 0, 0 });
const floor = lamp.on(.{ .r = 200, .g = 100, .b = 50 }, .{ 0, 1, 0 });
std.debug.print("{d} {d}", .{ wall.r, floor.r });
```

::: quiz What does it print?
- [ ] `200 200`
- [ ] `200 0`
- [ ] `100 200`
- [x] `0 200`

The lamp is right above. The floor faces it and keeps its colour. The wall is square to the light, and there's no light from around.
:::

## Fix it

```zig
pub fn on(lamp: Lamp, surface: Color, out: Arrow3) Color {
    const straight = ball.dot3(out, lamp.way);
```

```text
error: 'lamp.test.in the shade there's still the light from around' failed:
       expected 60, found 0
```

::: quiz The lit side of everything is right, but the sides in the shade are pitch black. What's missing?
- [ ] `out` has to be made 1 long
- [x] `@max(0, …)`: a surface that faces away takes light away instead of getting none
- [ ] The light from around has to be brighter
- [ ] `lamp.way` points the wrong way

The dot product goes down to -1. So the sun takes away what the sky gives.
:::

## Build it

### Exercise

Give the pines shadows on the ground. The ground near the road is almost flat, so there's a short way: move each corner of the pine **along the light** until it's on the ground. From a corner at height `h` above the foot, that's `h / way[1]` steps of `-way`. Draw that shape a few centimetres above the ground, in a dark colour that lets half of the grass through. For that, `DepthPicture` needs a way to paint something see-through: it checks the depth, but doesn't change it.

Tests first: at noon the shadow is right below the tree, with the sun at 45 degrees it's as long as the tree is high, and at night there's none. Then let the `day` go round, and watch the shadows wander.

```sh
zig build test --summary all
```

## Stretch

Go back to the star from [Lines on pixels](/maths/drawing/27-lines-on-pixels). Each point is joined to the one with twice its number. Try three times, four times, five times, and count the petals. Then try 2.0, 2.01, 2.02 and so on, and save a picture for each. ImageMagick turns them into a film: `magick -delay 4 star-*.ppm star.gif`.
