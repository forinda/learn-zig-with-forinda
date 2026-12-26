---
title: "Which way"
description: "Check your understanding of slopes, atan and atan2, the jump at 180 degrees, and the shortest way to turn."
group: "Angles"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 04-which-way
competency: "I can tell which way something is, and which way to turn towards it"
---

# Which way

**Read first:** [Which way](/maths/angles/04-which-way) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does `atan(up / across)` sometimes point the wrong way?
- [ ] It works in degrees
- [ ] Division rounds the slope
- [x] Opposite directions have the same slope
- [ ] It only works for a radius of 1

3, 4 and -3, -4 both give 1.33. The signs cancel out, and with them which half you're in.
:::

::: quiz A target is 5 to the left and 5 down. What angle does `atan2` give, in degrees?
- [ ] 45
- [ ] -45
- [ ] 135
- [x] -135

Left and down is the quarter from -180 to -90, and equal amounts are halfway through it.
:::

::: quiz You're at `me`, and an enemy is at `foe`. Which angle takes you straight away from it?
- [ ] `towards(me, foe)`
- [x] `towards(foe, me)`
- [ ] `-towards(me, foe)`
- [ ] `turn(me, foe)`

From the enemy to you, and on. A minus in front mirrors the angle up and down, which isn't the opposite direction.
:::

::: quiz You face 10 degrees and want to face 350. What does `turn` say, in degrees?
- [ ] 340
- [ ] 20
- [x] -20
- [ ] -340

350 is the same direction as -10. That's 20 degrees clockwise, and clockwise is negative.
:::

## Predict

```zig
const a = std.math.atan2(@as(f32, 2), 0);
std.debug.print("{d:.0}\n", .{degrees(a)});
```

::: quiz What does it print?
- [ ] 0
- [x] 90
- [ ] An error: division by zero
- [ ] nan

Up is first: 2 up and 0 across is straight up. `atan2` takes the two numbers apart, so it has no trouble with an across of 0.
:::

## Fix it

```zig
pub fn turn(from: f32, to: f32) f32 {
    return to - from;
}
```

```text
error: 'direction.test.the short way round, across the place where the angles jump' failed:
       actual -339.99997, not within absolute tolerance 0.001 of expected 20
```

::: quiz The guard spins almost all the way round. What's missing?
- [ ] `from - to` instead of `to - from`
- [ ] A larger tolerance
- [ ] Converting to degrees first
- [x] Bringing the answer between minus half a turn and half a turn

-340 and 20 end up in the same direction, and 20 is the short way. `@mod(to - from + pi, 2 * pi) - pi` finds it.
:::

## Build it

### Exercise

A guard that sees. Write `canSee(guard, facing, target, view, reach)`: true if the target is within `reach` and at most
half of `view` away from where the guard is facing, to either side. Tests first: right ahead, just outside the view on each
side, behind, too far away, and a guard that faces 180 degrees with a target a little below its line of sight. Then draw it:
mark every place on the canvas that the guard can see.

```sh
zig build test --summary all
```

## Stretch

A chase. A target moves round a circle, and a hunter follows it, about 20 times a second (the
[game loop](/guide/terminal-game/37-the-game-loop) shows how). In each frame the hunter turns towards the target by at most 5
degrees, then moves a little the way it's facing. Give the target twice the hunter's speed, then half. When does the hunter circle
without ever catching it?
