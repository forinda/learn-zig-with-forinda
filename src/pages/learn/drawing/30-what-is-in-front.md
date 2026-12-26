---
title: "What is in front"
description: "Check your understanding of the depth of each pixel, why nearness is mixed and not distance, and what the depth can't do."
group: "Drawing"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 30-what-is-in-front
competency: "I can draw things in any order, and still have the nearest one in front at every pixel"
---

# What is in front

**Read first:** [What is in front](/maths/drawing/30-what-is-in-front) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why can't you just sort things from far to near?
- [ ] Sorting is too slow for a computer
- [ ] It only works for triangles
- [x] Things can lie over each other in a ring, or go through each other, and then no order is right
- [ ] The camera doesn't know how far away things are

Sorting works for simple scenes. For these there's no right order that you could sort them into.
:::

::: quiz A pixel already has something with a nearness of 0.25. Now comes something 5 metres away. What happens?
- [x] Nothing, because 1 / 5 = 0.2 is less than 0.25
- [ ] It's painted, because 5 is more than 0.25
- [ ] It's painted, because it comes later
- [ ] Both colours are mixed

0.25 is 4 metres away. That's nearer than 5 metres, so it stays.
:::

::: quiz Why do we keep 1 divided by the distance, and not the distance?
- [ ] It needs less memory
- [ ] So that nothing is ever divided by 0
- [ ] Because distances can be negative
- [x] On the screen, it's 1 divided by the distance that changes evenly between two corners

Halfway between 2 and 10 metres on the screen is 3.33 metres, and not 6.
:::

::: quiz A window stands in front of a tree. In which order do you draw them?
- [ ] In any order, the depth takes care of it
- [x] First the tree, then the window
- [ ] First the window, then the tree
- [ ] The tree isn't drawn at all

If the window came first, its depth would refuse the tree. Solid things first, see-through ones after them.
:::

## Predict

```zig
const near: [2]f32 = .{ 1.0 / 1.0, 1.0 / 4.0 };
const middle = (near[0] + near[1]) / 2;
std.debug.print("{d:.2} {d:.2}", .{ middle, 1 / middle });
```

::: quiz What does it print?
- [ ] `0.63 2.50`
- [ ] `2.50 0.40`
- [x] `0.63 1.60`
- [ ] `0.25 4.00`

Halfway between 1 and 0.25 is 0.625, and 1 divided by that is 1.6 metres. That's the wall from the page.
:::

## Fix it

```zig
corner.* = camera.see(place) orelse return;
n.* = place[2] - camera.at[2];
// …
deep.set(spot.at, 1 / (near[0] * s[0] + near[1] * s[1] + near[2] * s[2]), color);
```

```text
error: 'depth.test.halfway on the screen isn't halfway there' failed:
       actual 6, not within absolute tolerance 0.01 of expected 3.33
```

::: quiz A sword goes through a shield, but it comes out in the wrong place. What's wrong?
- [ ] The three shares don't add up to 1
- [ ] The camera should be subtracted after mixing
- [ ] `1 /` has to go, so that the distance itself is stored
- [x] It mixes the distances and divides afterwards. It has to divide first, and mix the nearness

At the corners both are right, and in between only one of them is. That makes this bug so hard to see.
:::

## Build it

### Exercise

The doughnut, a famous little program. Its ring has two angles:

1. The first one goes round the tube: a circle of radius 1, whose middle is at 2, 0.
2. The second takes that circle round the middle of the ring. Use `turned` for it, on the numbers for across and ahead.

Go through both angles in small steps, for example 90 for the tube and 200 for the ring. Each pair of neighbours gives you four places, so two triangles for `DepthPicture.triangle`. Colour them by their number, light and dark like a chessboard. Then tip the whole ring a little, turn it further with each frame, and let it loop.

Tests first: every place is exactly 1 away from the circle in the middle of the tube, and the hole in the ring stays empty when you look straight through it.

```sh
zig build test --summary all
```

## Stretch

Go back to the star from [Lines on pixels](/maths/drawing/27-lines-on-pixels). Each point is joined to the one with twice its number. Try three times, four times, five times, and count the petals. Then try 2.0, 2.01, 2.02 and so on, and save a picture for each. ImageMagick turns them into a film: `magick -delay 4 star-*.ppm star.gif`.
