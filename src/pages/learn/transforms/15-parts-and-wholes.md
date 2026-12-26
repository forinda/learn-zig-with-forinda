---
title: "Parts and wholes"
description: "Check your understanding of parents and parts, the order down the tree, and wheels that roll."
group: "Transforms"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 15-parts-and-wholes
competency: "I can build a drawing from parts that hang on each other, and work out where each one is"
---

# Parts and wholes

**Read first:** [Parts and wholes](/maths/transforms/15-parts-and-wholes) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What does a wheel on a bicycle have to know?
- [ ] Where it is in the world
- [ ] How far the camera is away
- [x] Which part it hangs on, and its place on that part
- [ ] The places of all the other parts

The rest follows from its parent. When the bicycle moves, nothing in the wheel's place on it changes.
:::

::: quiz How do you get a part's matrix in the world?
- [x] The parent's matrix in the world times the part's place on it
- [ ] The part's place on its parent times the parent's matrix in the world
- [ ] The parent's matrix plus the part's
- [ ] The part's matrix times the camera

A point of the part meets the right matrix first and is then on the parent. The left one puts it in the world.
:::

::: quiz A character's hat always lags one frame behind the head. What's the most likely reason?
- [ ] The hat is too heavy to draw
- [ ] The camera is on the wrong part
- [x] The hat is worked out before the head
- [ ] The hat has no parent

It gets the head's place from the last frame. Parents have to come first.
:::

::: quiz A wheel with radius 2 rolls 6 to the right without slipping. How far does it turn?
- [ ] 12 radians, counterclockwise
- [ ] 6 radians, clockwise
- [x] 3 radians, clockwise
- [ ] 3 degrees, clockwise

The length on the road is the angle times the radius, so the angle is 6 / 2. Rolling to the right is clockwise.
:::

## Predict

```zig
const parts = [_]Part{
    .{ .parent = null, .on_parent = place.move(5, 0) },
    .{ .parent = 0, .on_parent = place.from(matrix.scale(2, 2)) },
    .{ .parent = 1, .on_parent = place.move(1, 3) },
};
var world: [3]Place = undefined;
inWorld(&parts, &world);
const p = place.put(world[2], .{ .x = 0, .y = 0 });
```

::: quiz Where is `p`?
- [ ] 6, 3
- [x] 7, 6
- [ ] 12, 6
- [ ] 1, 3

It's at 1, 3 on part 1, which makes everything twice as large: 2, 6. Part 0 moves that by 5, 0.
:::

## Fix it

```zig
world.* = part.on_parent.times(3, out[parent]);
```

```text
error: 'part.test.the shoulder moves the whole arm, and the elbow only what hangs on it' failed:
       actual 2, not within absolute tolerance 0.0001 of expected 0
```

::: quiz With a straight arm, the test passes. When the shoulder turns, it fails. Why?
- [ ] The list has the wrong order
- [ ] The shoulder has no parent
- [ ] The angle is in degrees
- [x] The two matrices are the wrong way round

The parent stands on the left: `out[parent].times(3, part.on_parent)`. With moves only, the order doesn't matter, and so a straight arm hides the bug.
:::

## Build it

### Exercise

A sun, an earth and a moon. The earth goes round the sun, the moon goes round the earth, and a little rocket goes round the moon. Give each part its parent and draw them on the canvas, with a dot for
each place the rocket has been. Then let the camera hang on any part you like: seen from the earth, the sun goes round. Tests first: the moon always keeps its distance from the earth,
and the part that the camera hangs on is always in the middle.

```sh
zig build test --summary all
```

## Stretch

Undo it. For a matrix with a determinant that isn't 0, there's another one that takes every point back. Find it by yourself: which two arrows must it have, so that
`back.after(m)` is `same`? Start with a scale, then a turn, then a slant, and only then look for a rule for all of them. The determinant is in it. Test it with twenty matrices, and
decide what your function returns when there's no way back.
