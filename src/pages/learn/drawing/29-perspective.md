---
title: "Perspective"
description: "Check your understanding of dividing by the distance, the horizon, wide and narrow views, and what's behind you."
group: "Drawing"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 29-perspective
competency: "I can turn places in space into pixels, and draw a road that runs to the horizon"
---

# Perspective

**Read first:** [Perspective](/maths/drawing/29-perspective) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A tree is 90 pixels tall. You walk until it's three times as far away. How tall is it now?
- [ ] 87 pixels
- [ ] 45 pixels
- [x] 30 pixels
- [ ] 10 pixels

You divide by the distance. Three times the distance is a third of the height.
:::

::: quiz In a photo, the horizon goes exactly through the top of a fence. How high was the camera?
- [x] As high as the fence
- [ ] On the ground
- [ ] That depends on how far away the fence was
- [ ] Twice as high as the fence

What's on the horizon is as high as the camera, near or far.
:::

::: quiz You make the view narrower, from 60 to 20 degrees. What happens?
- [ ] You see more, and everything is smaller
- [x] You see less, and everything is larger
- [ ] Only the far things change
- [ ] The horizon moves up

It's like looking through binoculars: the same pixels for a smaller piece of the world.
:::

::: quiz Why is the road drawn from far to near?
- [ ] It's faster that way
- [ ] The fog needs it
- [ ] The camera can only see far things first
- [x] What's drawn later covers what's under it, and near things should cover far ones

It works for a road. With things that go through each other it doesn't, and the next step deals with that.
:::

## Predict

```zig
// One metre at a distance of one metre is 50 pixels, and the middle is at 100, 50.
const camera: Camera = .of(200, 100, .{ 0, 2, 0 }, 90);
const p = camera.see(.{ -4, 0, 10 }).?;
std.debug.print("{d} {d}", .{ p.x, p.y });
```

::: quiz What does it print?
- [ ] `80 50`
- [x] `80 60`
- [ ] `120 60`
- [ ] `80 40`

At 10 metres, a metre is 5 pixels. It's 4 to the left, so 100 - 20. And the eye is at 2, so the ground is 2 below it: 50 + 10.
:::

## Fix it

```zig
pub fn see(camera: Camera, place: Arrow3) ?Pixel {
    const way = place - camera.at;
    const size = camera.zoom / way[2];
```

```text
error: 'camera.test.behind you there's nothing to see' failed:
       expected null, found .{ .x = 90, .y = 60 }
```

::: quiz Something 5 metres behind you turns up in the picture. What's missing?
- [ ] The zoom has to be above 0
- [ ] `way` should be `camera.at - place`
- [x] It must return null for everything nearer than `near`, before it divides
- [ ] The result has to be made positive

Dividing by -5 turns left into right and up into down. Something 1 metre to the right and above you appears on the left, below the horizon.
:::

## Build it

### Exercise

A drive through a forest. Put 200 trees at chance places on both sides of the road, each made of a brown trunk and two or three green triangles. Sort them by their distance and draw them from far to near. The arrow keys steer the camera to the left and right, and make it faster and slower. The faster you go, the wider the view, with a [spring](/maths/motion/20-springs) so that it
changes smoothly. Tests first: the trees are sorted, a tree behind you isn't drawn, and a tree you drive past gets larger with every frame until it's gone.

```sh
zig build test --summary all
```

## Stretch

Go back to the star from [Lines on pixels](/maths/drawing/27-lines-on-pixels). Each point is joined to the one with twice its number. Try three times, four times, five times, and count the petals. Then try 2.0, 2.01, 2.02 and so on, and save a picture for each. ImageMagick turns them into a film: `magick -delay 4 star-*.ppm star.gif`.
