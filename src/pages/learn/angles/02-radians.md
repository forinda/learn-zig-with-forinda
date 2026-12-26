---
title: "Radians"
description: "Check your understanding of pi, radians and degrees, arcs, and how far a turning wheel rolls."
group: "Angles"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 02-radians
competency: "I can measure distances and angles, and turn one into the other"
---

# Radians

**Read first:** [Radians](/maths/angles/02-radians) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What is one radian?
- [ ] A hundredth of a turn
- [ ] Half a turn
- [x] The angle that covers a piece of rim as long as the radius
- [ ] The way across the circle

It's about 57.3 degrees, on a circle of any size.
:::

::: quiz How many radians are there in a quarter turn?
- [ ] 90
- [ ] π
- [x] π/2
- [ ] 1/4

A whole turn is 2π, and a quarter of that is π/2, about 1.571.
:::

::: quiz A wheel with a radius of 0.5 m turns by 4 radians. How far does it roll?
- [ ] 8 m
- [x] 2 m
- [ ] 4 m
- [ ] It depends on π

The arc is the angle times the radius: 4 × 0.5.
:::

::: quiz A game moves a bike by `d` metres. By what angle must it turn the wheels?
- [ ] `d × radius`
- [x] `d / radius`
- [ ] `d × π`
- [ ] `360 / d`

It's `arc = angle × radius`, solved for the angle. Smaller wheels turn further.
:::

## Predict

```zig
const road = rolled(radians(180), 0.5);
```

::: quiz What is `road`, about?
- [ ] 90
- [ ] 3.142
- [x] 1.571
- [ ] 0.5

Half a turn is π radians, and π × 0.5 is 1.571.
:::

## Fix it

```zig
pub fn radians(degrees: f32) f32 {
    return degrees * std.math.pi / 180;
}

pub fn degrees(radians_: f32) f32 {
    return radians_ * 180 / std.math.pi;
}
```

```text
src/angle.zig:7:16: error: function parameter shadows declaration of 'degrees'
pub fn radians(degrees: f32) f32 {
               ^~~~~~~
src/angle.zig:11:5: note: declared here
pub fn degrees(radians_: f32) f32 {
~~~~^~
```

::: quiz What is Zig objecting to?
- [ ] `degrees` is a reserved word
- [ ] The functions must be in different files
- [x] The parameter has the same name as a function in this file, so `degrees` could mean either
- [ ] `radians` must return `f64`

In Zig a name can't hide another that's in reach. Give the parameter another name, such as `degrees_`.
:::

## Build it

### Exercise

`wrap`: bring any angle into the range from 0 up to, but not including, 2π. A wheel that has turned for an hour then has
an angle you can read. Tests first: 0, 2π, 7 whole turns and a quarter, and a negative angle. (`@mod` helps. Look up how
it differs from `@rem`.)

```sh
zig build test --summary all
```
