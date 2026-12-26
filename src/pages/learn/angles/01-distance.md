---
title: "Distance"
description: "Check your understanding of points, Pythagoras' theorem, distances between any two points, and comparing without a square root."
group: "Angles"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-distance
competency: "I can measure distances and angles, and turn one into the other"
---

# Distance

**Read first:** [Distance](/maths/angles/01-distance) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A rider is 6 along and 8 up from you. How far away are they in a straight line?
- [ ] 14
- [x] 10
- [ ] 100
- [ ] 7

36 + 64 = 100, and the square root of 100 is 10. 14 is the way round the corner.
:::

::: quiz `b.x - a.x` is -3. What does the minus do to the distance?
- [ ] It makes the distance smaller
- [ ] It makes the square root fail
- [x] Nothing: -3 times -3 is 9, the same as 3 times 3
- [ ] It must be removed with `@abs` first

That's why the distance is the same in both directions.
:::

::: quiz Why does `within` compare squares?
- [ ] Squares are more exact than distances
- [x] It gives the same answer without working out a square root
- [ ] A distance can be negative
- [ ] Zig has no square root for `f32`

For numbers that aren't negative, the larger one also has the larger square.
:::

::: quiz In the proof, the large square has sides of `along + up`. What fills it?
- [ ] Two squares, along² and up²
- [ ] Four squares
- [x] Four copies of the triangle, and the square on the long side
- [ ] Eight triangles

Counting its area both ways leaves away² = along² + up².
:::

## Predict

```zig
const a: Point = .{ .x = 1, .y = 1 };
const b: Point = .{ .x = 7, .y = 9 };
const near = within(a, b, 9);
```

::: quiz What is `near`?
- [ ] `true`: 7 and 9 are both at most 9
- [x] `false`: the distance is 10
- [ ] `true`: the distance is 8
- [ ] `false`: `a` isn't at 0, 0

The differences are 6 and 8, and their squares add up to 100. That's more than 9 × 9 = 81.
:::

## Fix it

```zig
var reach: u32 = 5;
// ...
const near = if (geometry.within(bike, r, reach)) "yes" else "no";
```

```text
src/main.zig:20:51: error: expected type 'f32', found 'u32'
        const near = if (geometry.within(bike, r, reach)) "yes" else "no";
                                                  ^~~~~
```

::: quiz `reach` has to change while the program runs. What's the simplest fix?
- [ ] Make `within` take a `u32`
- [x] Declare it as `var reach: f32 = 5;`
- [ ] Write `within(bike, r, 5)`
- [ ] Use `@intCast(reach)`

A length on the map is an `f32`, so give it that type from the start. `@intCast` only converts between whole-number types.
:::

## Build it

### Exercise

`nearest`: given a point and a slice of points, return the index of the closest one, or `null` for an empty slice. Compare
squares, not distances. Tests first: the empty slice, one point, and two that are equally far away (decide which wins,
and write it down in the test's name).

```sh
zig build test --summary all
```
