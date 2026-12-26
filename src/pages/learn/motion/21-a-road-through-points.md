---
title: "A road through points"
description: "Check your understanding of smooth roads through points, directions at the joins, and driving at an even speed."
group: "Motion"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 21-a-road-through-points
competency: "I can make a smooth road through any points, and drive along it at an even speed"
---

# A road through points

**Read first:** [A road through points](/maths/motion/21-a-road-through-points) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz When is there no corner where two pieces of the road meet?
- [ ] When both pieces are equally long
- [x] When the first arrives in the same direction in which the second leaves
- [ ] When the point is in the middle of its neighbours
- [ ] When both have the same handle

Both pieces already meet at the point. The direction is what's left to agree on.
:::

::: quiz The point before is at 0, 0, this one at 5, 5, and the one after at 8, 2. In which direction does the road pass?
- [ ] 5, 5
- [ ] 3, -3
- [x] 4, 1
- [ ] 8, 2

It's half of the way from the one before to the one after. The point itself doesn't matter for that.
:::

::: quiz You move one point of a long track. What happens to the road?
- [ ] All of it changes
- [ ] Only the two pieces that touch the point change
- [x] Two pieces on each side change
- [ ] Nothing until you measure it again

The two pieces that touch it, and one more on each side, because the point is a neighbour there and changes the direction.
:::

::: quiz Why does the car need a ruler?
- [ ] The road could be too long
- [ ] Without it, the car leaves the road
- [ ] It makes the bends rounder
- [x] Equal steps of time aren't equally long pieces of road

Every piece takes the same time, long or short. With the ruler you ask for metres.
:::

## Predict

```zig
const square = [_]Point{ .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 0 }, .{ .x = 4, .y = 4 }, .{ .x = 0, .y = 4 } };
const p = at(&square, 6);
```

::: quiz Where is `p`?
- [ ] There's an error, as there are only four points
- [ ] 0, 0
- [x] 4, 4
- [ ] 0, 4

The road is closed. 4 is the first point again, 5 the second, and 6 the third.
:::

## Fix it

```zig
const after = vector.moved(a, ahead(points, i).times(1.0 / 3.0));
const before = vector.moved(b, ahead(points, i + 1).times(1.0 / 3.0));
```

```text
error: 'road.test.there's no corner: it leaves a point as it came' failed:
error: 'road.test.twelve points on a circle give a circle' failed:
       actual 13.874202, not within absolute tolerance 0.05 of expected 12.566371
```

::: quiz The road goes through all the points, but it has a little hook at each one. Why?
- [ ] The handles are too short
- [ ] `ahead` takes the wrong neighbours
- [ ] The points aren't in order
- [x] The second handle lies behind the point and not in front of it

The road should come from the handle to `b`, so the handle must be before `b`: `-1.0 / 3.0`. With this bug it runs past the point and comes back.
:::

## Build it

### Exercise

A race. Read the points of a track from a text file, one per line, and draw it. Then let three cars drive on it. Each has its own top speed, and each slows down for bends: look a little ahead, see how much the direction turns, and
take the speed down with it. Print the order after each round. Tests first: a car on a circle keeps its speed, a car is slower in a tight bend than on a straight, and no car ever leaves the road.

```sh
zig build test --summary all
```

## Stretch

Make a jump that feels good. Real platform games cheat, and you can too: pull harder on the way down than on the way up, make the jump lower if the key is let go early, and let the player still jump up to 0.1 seconds after walking off an edge. Add them one
at a time, and write a test for each that says in numbers what has changed.
