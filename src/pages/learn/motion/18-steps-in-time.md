---
title: "Steps in time"
description: "Check your understanding of orbits, errors that add up or cancel, and testing what must not change."
group: "Motion"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 18-steps-in-time
competency: "I can step something through time without it gaining speed from nothing, and test that over a long run"
---

# Steps in time

**Read first:** [Steps in time](/maths/motion/18-steps-in-time) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why doesn't a planet fall into the sun?
- [ ] The sun doesn't pull it that far away
- [ ] Something pushes it outwards
- [x] It does fall, but it's so fast sideways that it always falls past the sun
- [ ] It's too heavy

The pull only bends its path. Without the pull, it would fly straight on.
:::

::: quiz The planet is three times as far from the sun. How strong is the pull now?
- [ ] A third
- [ ] A sixth
- [x] A ninth
- [ ] The same

It's divided by the distance times itself, and 3 × 3 is 9.
:::

::: quiz Both ways are wrong after one step. Why is "speed first" still the better one?
- [ ] Its error is much smaller in each step
- [x] Its errors go to both sides and nearly cancel, and the other way's all go outwards
- [ ] It takes fewer steps
- [ ] It works out the pull twice

One step tells you little. What counts is what happens after thousands of them.
:::

::: quiz With "place first" the planet drifts away. You take ten times as many steps. What happens?
- [ ] It stays on the circle
- [ ] It drifts just as fast
- [ ] It falls into the sun
- [x] It drifts more slowly, but it still leaves

Smaller steps put it off. Changing the order takes the cause away.
:::

## Predict

```zig
var ball: Body = .{ .at = .{ .x = 0, .y = 0 }, .speed = .{ .x = 0, .y = 0 } };
for (0..2) |_| ball.advance(.{ .x = 0, .y = -10 }, 1);
```

::: quiz `advance` changes the speed first. Where's the ball after these two seconds?
- [ ] At -10
- [ ] At -20
- [x] At -30
- [ ] At -40

The speed is -10 and then -20, and the ball moves by both. Exactly, it would be -20, and "place first" gives -10. With steps of a whole second, both are far off.
:::

## Fix it

```zig
const strength = 64 / (distance * distance);
return to_sun.times(strength);
```

```text
error: 'orbit.test.one step by hand' failed:
       expected -2, found -8
```

::: quiz The pull is four times too strong here, 4 away from the sun. What was forgotten?
- [ ] The minus
- [ ] The second distance under the 64
- [x] The arrow to the sun is 4 long already, and has to be made 1 long first
- [ ] The seconds

Divide by the distance once more: `to_sun.times(strength / distance)`. At a distance of 1 you'd never notice, as the arrow is 1 long there.
:::

## Build it

### Exercise

A small solar system: a sun and three planets at different distances, each with the speed for its circle. Then add a comet that starts far out and slow, and watch it race past the sun. Give each planet a trail that fades: `#`, then `+`, then `.`. Tests first: work out the
speed for a circle at any distance, check that each planet keeps its distance for fifty rounds, and find out how many times longer a round takes at four times the distance. (Johannes Kepler found the rule for that. Can you?)

```sh
zig build test --summary all
```

## Stretch

Make a jump that feels good. Real platform games cheat, and you can too: pull harder on the way down than on the way up, make the jump lower if the key is let go early, and let the player still jump up to 0.1 seconds after walking off an edge. Add them one
at a time, and write a test for each that says in numbers what has changed.
