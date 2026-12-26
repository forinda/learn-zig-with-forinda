---
title: "Did it hit?"
description: "Check your understanding of circles, boxes, rays, fast bullets and bounces."
group: "Vectors"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 11-did-it-hit
competency: "I can tell what hits what, even between two frames, and make it bounce"
---

# Did it hit?

**Read first:** [Did it hit?](/maths/vectors/11-did-it-hit) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Two circles have radius 2 and 3, and their middles are 4 apart. Do they touch?
- [ ] No, 4 is more than 3
- [x] Yes, 4 is less than 5
- [ ] Only if they move
- [ ] You need the angle between them

Add the radii and compare: 2 + 3 is 5, and 4 is less than that. An angle is never needed for circles.
:::

::: quiz Why isn't it enough to ask if a corner of one box is inside the other?
- [ ] It's too slow
- [ ] Corners can't be compared
- [x] Two boxes can cross without any corner inside the other
- [ ] It only works for squares

Think of a cross made of two planks. Ask if they overlap from left to right **and** from bottom to top.
:::

::: quiz A bullet flies through a thin wall without a hit. What cures it for good?
- [ ] A larger bullet
- [ ] Checking twice in each frame
- [x] Asking what a ray hits between its old place and its new one
- [ ] Comparing the squares of the distances

Checking more often makes it rarer, but a faster bullet still gets through. A ray looks at the whole way.
:::

::: quiz For a ray and a circle, `along` is 10, `aside` is 3 and the radius is 5. How far is it to the hit?
- [ ] 10
- [ ] 7
- [x] 6
- [ ] 5

half is √(25 - 9) = 4, and the ray goes in that much before the place beside the middle: 10 - 4.
:::

## Predict

```zig
const box: Box = .{ .low = .{ .x = 0, .y = 0 }, .high = .{ .x = 4, .y = 2 } };
const p = box.nearest(.{ .x = 7, .y = 1 });
```

::: quiz What is `p`?
- [ ] 4, 2
- [x] 4, 1
- [ ] 7, 1
- [ ] 2, 1

7 is pushed back to 4, and 1 is in the range already. It's a place on the right side, not a corner.
:::

## Fix it

```zig
pub fn ray(from: Point, direction: Arrow, circle: Circle) ?f32 {
    const there = vector.way(from, circle.at);
    const along = there.dot(direction);
    const aside = there.cross(direction);
    const rest = circle.radius * circle.radius - aside * aside;
    if (rest < 0) return null;
    const half = @sqrt(rest);
    return along - half;
}
```

```text
error: 'hit.test.a ray: straight at it, past it, away from it, from inside' failed:
       expected null, found -6
```

::: quiz In the game, the player shoots to the right and an enemy on the left dies. What's missing?
- [ ] `aside` should never be below 0
- [x] A check that the circle isn't behind
- [ ] The direction isn't 1 long
- [ ] The enemy's radius is too large

A distance of -6 means "6 back". Return `null` if even the far side, `along + half`, is below 0, and return 0 if the ray starts inside.
:::

## Build it

### Exercise

Breakout. A ball, three walls, a paddle and two rows of bricks on the canvas. The ball bounces off everything, and a brick that's hit is gone.
Tests first: a ball between two bricks hits only the nearer one, a brick is hit once and not again in the next frame, and a ball that's
faster than a brick is thick doesn't fly through it. Let the paddle follow the ball on its own first. When you want to steer it yourself,
[Reading keys](/guide/terminal-game/36-reading-keys) shows you how.

```sh
zig build test --summary all
```

## Stretch

A ray tracer. Make `ray` work in 3D with `dot3`. There's no single number for `aside` now, but you can get its square: the square of the way's length, minus `along`
squared. Then send one ray straight ahead through each character of the canvas, and see where it hits a ball.

At that place the surface faces from the ball's middle to the hit, so `shade` gives you the brightness. Put a second ball between the first one and the
light. Now send another ray, from the hit towards the light: if it hits something, that place is in shadow. You get a shadow that falls across a ball, and nobody drew it.
