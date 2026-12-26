---
title: "Cross product"
description: "Check your understanding of the cross product: left or right, areas, what's inside a triangle, and which way a side in 3D faces."
group: "Vectors"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 10-cross-product
competency: "I can use the cross product to tell left from right, fill a triangle and find the way a side faces"
---

# Cross product

**Read first:** [Cross product](/maths/vectors/10-cross-product) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What is (2, 1) × (3, 4)?
- [ ] 10
- [x] 5
- [ ] -5
- [ ] 11

Crosswise: 2 × 4 - 1 × 3 = 5. The first answer is the dot product, 2 × 3 + 1 × 4.
:::

::: quiz For the way you walk and the way to a door, the dot product is -3 and the cross product is -2. Where's the door?
- [ ] In front, on the left
- [ ] In front, on the right
- [ ] Behind, on the left
- [x] Behind, on the right

The dot product below 0 means behind. The cross product below 0 means right.
:::

::: quiz The cross product of two arrows is 12. How large is the triangle that has them as two of its sides?
- [ ] 12
- [x] 6
- [ ] 24
- [ ] It depends on the angle

12 is the slanted box, and the triangle is half of it. The angle is in the 12 already.
:::

::: quiz In 3D, what do you get from the cross product of two edges of a flat side?
- [ ] The brightness of the side
- [ ] The middle of the side
- [x] An arrow that points straight out of the side, or straight in
- [ ] A third edge

Out or in depends on the order. The brightness comes after that, from the dot product with the light.
:::

## Predict

```zig
const t: Triangle = .{ .a = .{ .x = 0, .y = 0 }, .b = .{ .x = 0, .y = 2 }, .c = .{ .x = 5, .y = 0 } };
const area = t.area();
```

::: quiz What is `area`?
- [ ] 5
- [ ] 10
- [x] -5
- [ ] 0

The arrows are 0, 2 and 5, 0, so it's 0 × 0 - 2 × 5 = -10, and half of that. The corners go round to the right, with the clock, so it's below 0.
:::

## Fix it

```zig
pub fn contains(t: Triangle, p: Point) bool {
    const ab = way(t.a, t.b).cross(way(t.a, p));
    const bc = way(t.b, t.c).cross(way(t.b, p));
    const ca = way(t.c, t.a).cross(way(t.c, p));
    return ab >= 0 and bc >= 0 and ca >= 0;
}
```

```text
error: 'triangle.test.inside, outside, and on an edge, whichever way round' failed:
       src/triangle.zig:39:9: 0x125f2be in test.inside, outside, and on an edge, whichever way round (main.zig)
               try std.testing.expect(tri.contains(.{ .x = 1, .y = 1 }));
```

::: quiz Some triangles are filled well, and others don't appear at all. Which ones are missing?
- [ ] The very small ones
- [ ] The ones with a corner off the picture
- [x] The ones whose corners go round to the right
- [ ] The ones that are far from the middle

For those, a point inside is on the right of every edge, and all three numbers are below 0. Accept both: all three at least 0, or all three at most 0.
:::

## Build it

### Exercise

A tank. It drives forward and can turn at most 3 degrees in each frame. In each frame the cross product tells it which way to turn towards its target,
and the dot product whether the target is behind it. Tests first: a target straight ahead doesn't make it turn, a target on the left makes it
turn left, and one exactly behind it makes it turn too, though the cross product is 0. Draw the tank as a triangle, filled with `fill`, and give it
a new target when it arrives.

```sh
zig build test --summary all
```

## Stretch

The doughnut, a famous little program. A ring's surface has two angles. The first goes round the tube: a circle of radius 1, whose middle is at 2, 0. The
second takes that circle round the middle of the ring. Use `turned` for the second, on the across and depth numbers. For each pair of angles you get a place, and
from the same two angles the way the surface faces there. Its brightness is a dot product with the light.

The cube could leave out its hidden sides. Here that isn't enough, because one part of the ring can cover another. Many places end up in the same character. Keep the one nearest to you: that takes a second table, with the depth of what's drawn so far. Then turn the whole
doughnut a little for each frame, and let it loop.
