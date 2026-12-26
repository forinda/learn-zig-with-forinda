---
title: "Dot product"
description: "Check your understanding of the dot product: in front or behind, shadows, a guard's view, sliding along walls, and light."
group: "Vectors"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 09-dot-product
competency: "I can use the dot product to tell what's in front, what's in view and how bright a surface is"
---

# Dot product

**Read first:** [Dot product](/maths/vectors/09-dot-product) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What is (2, 5) · (4, -1)?
- [ ] 8, -5
- [x] 3
- [ ] 13
- [ ] 10

2 × 4 is 8, and 5 × -1 is -5. Together that's 3: one number, not an arrow.
:::

::: quiz The dot product of the way you look and the way to a coin is -2. Where's the coin?
- [ ] On your left
- [ ] On your right
- [x] Behind you
- [ ] 2 steps away

Below 0 means behind. The dot product says nothing about left or right.
:::

::: quiz Two arrows are both 1 long, and their dot product is 0. What's the angle between them?
- [ ] 0 degrees
- [ ] 45 degrees
- [x] 90 degrees
- [ ] 180 degrees

For unit arrows it's the cosine of the angle, and cos(90°) is 0. At 0 degrees it would be 1.
:::

::: quiz A lamp shines from straight above. Which part of a ball is darkest, if only this light counts?
- [ ] The top
- [ ] Only the very lowest point
- [x] The whole lower half
- [ ] The side facing you

There the surface faces away from the light, so the dot product is below 0, and that counts as no light at all.
:::

## Predict

```zig
const p = slide(.{ .x = 3, .y = -2 }, .{ .x = 0, .y = 1 });
```

::: quiz A ball flies at 3, -2 onto flat ground. What's left?
- [ ] 0, 0
- [ ] 3, 2
- [x] 3, 0
- [ ] 0, -2

It goes into the ground at 2 each second, and that part is taken away. The part along the ground stays. The second answer would be a bounce.
:::

## Fix it

```zig
pub fn sees(from: Point, facing: Arrow, half: f32, target: Point) bool {
    const there = way(from, target);
    return there.dot(facing) >= @cos(half);
}
```

```text
error: 'vector.test.how far away it is doesn't change what's in view' failed:
       src/vector.zig:155:9: 0x125a721 in test.how far away it is doesn't change what's in view (main.zig)
               try std.testing.expect(sees(me, right, angle.radians(60), .{ .x = 2 * k, .y = 3 * k })); // 56 degrees
```

::: quiz The guard misses a target right beside its nose, and sees others that are far off to the side. What's wrong?
- [ ] `>=` should be `<=`
- [x] The way to the target isn't 1 long
- [ ] `half` should be in degrees
- [ ] `facing` should be the target's way

The answer grows with the distance, and only for unit arrows is it a cosine. Use `unit()`, and decide what happens if both are in the same place.
:::

## Build it

### Exercise

Sneak past the guard. The guard stands in the middle of the canvas and turns slowly. Mark every place in view with a `.`, if it's no more than 5 steps away,
and draw a player who walks across. When the guard sees the player, draw an `!` in place of the player. Tests first: a player behind the
guard isn't seen, one in front but too far away isn't either, and the same player is seen once the guard has turned round.

```sh
zig build test --summary all
```

## Stretch

The doughnut, a famous little program. A ring's surface has two angles. The first goes round the tube: a circle of radius 1, whose middle is at 2, 0. The
second takes that circle round the middle of the ring. Use `turned` for the second, on the across and depth numbers. For each pair of angles you get a place, and
from the same two angles the way the surface faces there. Its brightness is a dot product with the light.

Many places end up in the same character. Keep the one nearest to you: that takes a second table, with the depth of what's drawn so far. Then turn the whole
doughnut a little for each frame, and let it loop.
