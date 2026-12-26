---
title: "Turning in 3D"
description: "Check your understanding of axes, yaw, pitch and roll, gimbal lock, and quaternions."
group: "Transforms"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 16-turning-in-3d
competency: "I can turn things in space without locking up, and go smoothly from one position to another"
---

# Turning in 3D

**Read first:** [Turning in 3D](/maths/transforms/16-turning-in-3d) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What happens in gimbal lock?
- [ ] The program stops
- [ ] All three angles become zero
- [x] Two of the three angles turn round the same line, so one way of turning is lost
- [ ] The length of the arrows changes

With the nose straight down, the nose is on the upright line. Yaw and roll then do the same thing.
:::

::: quiz What do the four numbers of a quaternion hold?
- [ ] Yaw, pitch, roll and the length
- [x] One axis and one angle, as the cosine and sine of half the angle
- [ ] A point in space, and an extra 1
- [ ] The first row of a 4 × 4 matrix

Any turn in space is one turn round one axis, and that's what it stores.
:::

::: quiz Which quaternion is no turn at all?
- [ ] w = 0, v = 0, 0, 0
- [x] w = 1, v = 0, 0, 0
- [ ] w = 0, v = 1, 0, 0
- [ ] w = 1, v = 1, 1, 1

The cosine of 0 is 1, and its sine is 0. The first one isn't a turn, as its length is 0. The third is half a turn round x.
:::

::: quiz You mix two quaternions to get halfway, and the character turns nearly all the way round. What did you forget?
- [ ] To use radians
- [ ] To do the parents first
- [ ] To swap yaw and roll
- [x] To flip one of them when their dot product is below 0

Both signs are the same position, but only one of them is the short way.
:::

## Predict

```zig
const q: Quaternion = .about(.{ 0, 0, 1 }, angle.radians(90));
const p = q.after(q).apply(.{ 1, 0, 5 });
```

::: quiz What is `p`, apart from tiny rounding errors?
- [ ] 0, 1, 5
- [ ] 1, 0, -5
- [x] -1, 0, 5
- [ ] -1, 0, -5

Two quarter turns round z are half a turn. The 5 is along the axis, so it stays.
:::

## Fix it

```zig
pub fn between(a: Quaternion, b: Quaternion, t: f32) Quaternion {
    const near: f32 = t;
```

```text
error: 'quaternion.test.between 10 and 350 degrees lies 0, and not 180' failed:
       actual -3, not within absolute tolerance 0.0001 of expected 3
```

::: quiz Halfway between 10 and 350 degrees it looks backwards. What's missing?
- [ ] The result isn't 1 long
- [x] The minus for `b` when the two quaternions point away from each other
- [ ] The angles must be halved
- [ ] 350 is too large for a quaternion

`if (a.w * b.w + dot3(a.v, b.v) < 0) -t else t`. The same trap as with angles in [Which way?](/maths/angles/04-which-way), where 350 and 10 are close together as well.
:::

## Build it

### Exercise

Fly a paper plane. Build it from three or four triangles, and keep its position in space as **one quaternion**. Each command turns it a little round one of its **own** axes: nose up, nose down, roll left, roll right. Then fly a loop, and
fly straight up and roll there, where three angles would lock. Tests first: 36 times 10 degrees nose up gives the first position back, the length of the quaternion stays 1 after a thousand small turns (what can you do if it doesn't?), and a
turn round the plane's own axis isn't the same as one round the world's. Which side does the new turn have to stand on?

```sh
zig build test --summary all
```

## Stretch

Undo a matrix. For a 2 × 2 one with a determinant that isn't 0, there's another one that takes every point back. Find it by yourself: which two arrows must it have, so that
`back.after(m)` is `same`? Start with a scale, then a turn, then a slant, and only then look for a rule for all of them. The determinant is in it. Test it with twenty matrices, and
decide what your function returns when there's no way back.
