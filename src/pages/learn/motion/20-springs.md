---
title: "Springs"
description: "Check your understanding of stiffness, braking, critical damping, and goals that change on the way."
group: "Motion"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 20-springs
competency: "I can let something follow a goal with a spring, and choose how much it wobbles"
---

# Springs

**Read first:** [Springs](/maths/motion/20-springs) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What does the braking depend on?
- [ ] How far the goal is
- [x] How fast it is
- [ ] How long it has been moving
- [ ] How stiff the spring is

The spring's pull depends on the distance, and the braking on the speed. When it stands still, nothing is braked.
:::

::: quiz A menu wobbles three times before it stops. What do you change?
- [ ] Less braking
- [ ] More stiffness
- [x] More braking
- [ ] Longer steps

More stiffness would make it quicker, and with the same braking it would wobble even more.
:::

::: quiz The stiffness is 25. Which braking never goes past the goal, and is still as quick as possible?
- [ ] 5
- [x] 10
- [ ] 25
- [ ] 50

2 × √25 = 10. With 50 it doesn't go past either, but it creeps.
:::

::: quiz Why is a spring good for something the user can stop halfway?
- [ ] It's faster than easing
- [ ] It always takes the same time
- [ ] It remembers where it started
- [x] It keeps its place and speed, so a new goal bends its way without a jerk

An easing curve is planned from start to end. A spring decides again in each step.
:::

## Predict

```zig
var spring: Spring = .{ .stiffness = 50, .braking = 10, .at = 4, .speed = 2 };
spring.advance(4, 0.1);
```

::: quiz It's exactly at its goal, but still moving. Where is it after this step?
- [x] Still at 4
- [ ] At 4.2
- [ ] At 3.8
- [ ] At 2

The pull is 50 × 0 - 10 × 2 = -20, and for 0.1 seconds that's -2. So the speed goes from 2 to 0 first, and then it doesn't move.
:::

## Fix it

```zig
const pull = spring.stiffness * (goal - spring.at) + spring.braking * spring.speed;
```

```text
error: 'spring.test.one step by hand' failed:
       actual 2.19, not within absolute tolerance 0.0001 of expected 1.79
```

::: quiz The first step is right, and the second is wrong. Why only the second?
- [ ] The goal has changed
- [ ] The step is too long
- [ ] The stiffness is used twice
- [x] The braking has the wrong sign, and at the start there's no speed to brake

It pushes instead of braking, so the spring gets faster and faster. It has to be a minus. In the first step the speed is 0, so the bug can't show.
:::

## Build it

### Exercise

A camera for a game. A player walks left and right over a long, bumpy landscape of characters, steered with the keys, and the camera follows with a spring that's just right. Then make it better: let it look a little ahead of the player, in the direction of walking, and add a shake with a
second, weakly braked spring when the player lands after a jump. Tests first: when the player stands still, the camera ends exactly on them; it never goes past; and the picture is the same at 30 and at 144 frames a second.

```sh
zig build test --summary all
```

## Stretch

Make a jump that feels good. Real platform games cheat, and you can too: pull harder on the way down than on the way up, make the jump lower if the key is let go early, and let the player still jump up to 0.1 seconds after walking off an edge. Add them one
at a time, and write a test for each that says in numbers what has changed.
