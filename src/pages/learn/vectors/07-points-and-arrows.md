---
title: "Points and arrows"
description: "Check your understanding of places and arrows, the way from one to another, adding and stretching, and moving by a speed."
group: "Vectors"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 07-points-and-arrows
competency: "I can move things by adding and stretching arrows"
---

# Points and arrows

**Read first:** [Points and arrows](/maths/vectors/07-points-and-arrows) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz You're at 5, 1, and a coin is at 2, 3. Which arrow takes you to it?
- [ ] 7, 4
- [ ] 3, -2
- [x] -3, 2
- [ ] 2, 3

Target minus me: 2 - 5 and 3 - 1. The second answer goes from the coin to you.
:::

::: quiz The arrow 4, -2 is multiplied by -0.5. What does the new one do?
- [ ] It points the same way, half as long
- [x] It points the opposite way, half as long
- [ ] It points the opposite way, twice as long
- [ ] It's no longer an arrow

It's -2, 1. The minus turns it round, and the 0.5 makes it shorter.
:::

::: quiz A boat crosses a river 10 wide. Its engine gives 0, 2 each second, and the river 1.6, 0. How long does it take?
- [ ] Longer than 5 seconds, because the way is slanted
- [x] 5 seconds
- [ ] Less than 5 seconds, because the river helps
- [ ] 6.25 seconds

Only the 2 up brings it across, and the river adds nothing to that. The way is longer, but the boat is faster along it.
:::

::: quiz Why multiply a speed by the time the frame took?
- [ ] To keep the numbers small
- [ ] To turn the arrow the right way
- [x] So that things move equally fast whatever the frame rate is
- [ ] Because a speed is a place

The speed is for a whole second. A frame is a part of one, so it moves that part of the arrow.
:::

## Predict

```zig
const here: Point = .{ .x = 0, .y = 4 };
const there: Point = .{ .x = 8, .y = 0 };
const p = moved(here, way(here, there).times(0.25));
```

::: quiz Where is `p`?
- [ ] 8, 0
- [ ] 2, 1
- [x] 2, 3
- [ ] 6, 1

The way is 8, -4, and a quarter of it is 2, -1. From 0, 4 that leads to 2, 3.
:::

## Fix it

```zig
const next = moved(here, there);
```

```text
src/vector.zig:55:30: error: expected type 'vector.Arrow', found 'geometry.Point'
    const next = moved(here, there);
                             ^~~~~
```

::: quiz The ship should go all the way from `here` to `there`. What fits?
- [ ] `moved(there, here)`
- [x] `moved(here, way(here, there))`
- [ ] Change `there` to an `Arrow` with the same numbers
- [ ] `moved(here, way(there, here))`

`there` is a place, and `moved` needs the way to it. The third answer compiles, but the ship ends at the sum of the two places.
:::

## Build it

### Exercise

A ship in the wind. It has a place and a speed. Each frame, first the speed changes by the wind, times the frame's seconds, and
then the place changes by the speed. Tests first: without wind it moves in a straight line, two winds have the same effect as their
sum, and a wind against the ship stops it and then blows it back. Draw its trail on the canvas, one mark for every quarter of a second.

```sh
zig build test --summary all
```

## Stretch

A curve from arrows alone. Take three points: a start, an end, and one in between that pulls. For a part `t` from 0 to 1, find the place
that's `t` of the way from the start to the middle one, and the place that's `t` of the way from the middle one to the end. Then go `t` of the way
from the first of these to the second. Draw it for 40 values of `t`. That's a **Bézier curve**, the kind that fonts and drawing programs
use. Which of the three points does it go through?
