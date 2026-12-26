---
title: "Speed and acceleration"
description: "Check your understanding of speed, acceleration, designing a jump, and equal steps at any frame rate."
group: "Motion"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 17-speed-and-acceleration
competency: "I can make things fall and jump the way I want, the same at every frame rate"
---

# Speed and acceleration

**Read first:** [Speed and acceleration](/maths/motion/17-speed-and-acceleration) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What does acceleration say?
- [ ] How fast something is
- [x] How much the speed changes each second
- [ ] How much the place changes each second
- [ ] How long a frame takes

The change of the place each second is the speed. Acceleration is one further along the chain.
:::

::: quiz A ball is thrown straight up. What's its speed at the very top?
- [x] 0
- [ ] The same as at the start
- [ ] As large as the pull
- [ ] Half the start speed

For a moment it stands still. The pull is still there, and that's why it doesn't stay.
:::

::: quiz A game moves its player by 5 each frame. What happens on a screen with twice as many frames a second?
- [ ] Nothing, as 5 is 5
- [ ] The picture gets smoother, and that's all
- [x] The player is twice as fast
- [ ] The player is half as fast

There are twice as many frames in a second, and each one moves the player by 5. Multiply by the seconds that passed.
:::

::: quiz Why cut time into equal steps, if you multiply by the seconds already?
- [ ] It's faster
- [ ] The screen can only show equal steps
- [ ] Floats are exact then
- [x] The error of each step depends on its length, so long frames give another jump than short ones

With equal steps the error is still there, but it's the same on every computer.
:::

## Predict

```zig
var ball: Body = .{ .at = .{ .x = 0, .y = 10 }, .speed = .{ .x = 2, .y = 4 } };
ball.advance(.{ .x = 0, .y = -8 }, 0.5);
```

::: quiz Where's the ball now?
- [ ] 1, 12
- [x] 1, 10
- [ ] 2, 14
- [ ] 1, 8

The speed changes first: 4 - 8 × 0.5 = 0 upwards. So it doesn't move up at all in this step, and goes 2 × 0.5 = 1 across.
:::

## Fix it

```zig
pub fn advance(body: *Body, pull: Arrow, seconds: f32) void {
    body.speed = body.speed.plus(pull);
    body.at = vector.moved(body.at, body.speed.times(seconds));
}
```

```text
error: 'motion.test.one second of falling, in ten steps' failed:
       actual -100, not within absolute tolerance 0.0001 of expected -10
```

::: quiz After one second the ball is ten times too fast. Why ten?
- [ ] The pull is 10
- [ ] The place is worked out too late
- [x] The whole pull is added in each of the ten steps, and not a tenth of it
- [ ] The minus is counted twice

`pull.times(seconds)` is missing. The pull is the change for a whole second, and each step is only a tenth of one.
:::

## Build it

### Exercise

A little cannon. Start a ball from the lower left with a given angle and speed, and draw its whole path on the canvas with one dot for each tenth of a second. Then let the cannon aim by itself: given a target on the ground, find an
angle that hits it, by trying them all in steps of a degree. Tests first: 45 degrees goes furthest, 30 and 60 degrees land at nearly the same place, and it lands at the same place at 20 and at 144 frames a second.

```sh
zig build test --summary all
```

## Stretch

Make a jump that feels good. Real platform games cheat, and you can too: pull harder on the way down than on the way up, make the jump lower if the key is let go early, and let the player still jump up to 0.1 seconds after walking off an edge. Add them one
at a time, and write a test for each that says in numbers what has changed.
