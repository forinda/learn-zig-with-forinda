---
title: "Easing"
description: "Check your understanding of mixing, easing curves, following a goal that moves, and bent paths."
group: "Motion"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 19-easing
competency: "I can move anything from A to B so that it feels right, along a straight or a bent path"
---

# Easing

**Read first:** [Easing](/maths/motion/19-easing) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What does an easing curve change?
- [ ] Where something starts and ends
- [ ] How long it takes
- [x] How far along it is at each moment between
- [ ] How many frames there are

0 stays 0 and 1 stays 1, so the ends and the duration are the same. Only the way between them feels different.
:::

::: quiz A window pops up when you press a key. Which curve fits best?
- [ ] Even
- [ ] Gentle start
- [x] Gentle end
- [ ] It makes no difference

It has to react at once, so it's fast at the beginning, and it arrives softly. A gentle start feels as if the computer hesitates.
:::

::: quiz `here = mix(here, goal, 0.1)` in each frame. What's wrong with it?
- [ ] It never moves
- [x] It's faster on a screen with more frames a second
- [ ] It goes past the goal
- [ ] It only works for points

It goes a tenth of what's left each frame, and not in each piece of time. `approach(seconds, half)` turns seconds into the right part.
:::

::: quiz What does the handle of a bent path do?
- [ ] The path goes through it
- [ ] It's the middle of the path
- [ ] It sets the speed
- [x] It says in which direction the path leaves and from where it arrives

The path is pulled towards it and never gets there.
:::

## Predict

```zig
var here: f32 = 80;
for (0..3) |_| here = mix(here, 0, approach(0.2, 0.2));
```

::: quiz What is `here`?
- [ ] 0
- [x] 10
- [ ] 20
- [ ] 26.7

Half of what's left is gone after 0.2 seconds. So it's 40, then 20, then 10.
:::

## Fix it

```zig
pub fn mix(a: f32, b: f32, t: f32) f32 {
    return a + b * t;
}
```

```text
error: 'ease.test.mix: the ends, the middle, and a start that isn't 0' failed:
       expected 20, found 25
```

::: quiz In your first try it worked, from 0 to 100. From 10 to 30 it doesn't. Why?
- [ ] `t` is above 1
- [ ] 10 is too small
- [ ] `a` and `b` are the wrong way round
- [x] It goes `b` far, and not the way from `a` to `b`

The way is `b - a`. When `a` is 0, that's the same as `b`, and that hides the bug. So test with a start that isn't 0.
:::

## Build it

### Exercise

A little train on a bent track. Draw a path from three points, and let a train of four wagons run along it. With `bend` alone, the wagons bunch up at the ends and spread out in the middle, or the other way round. Make the speed even: walk along the path in 100 small steps, write down how
long it is up to each one, and look up which $t$ belongs to a length. Tests first: ten equal lengths are really equal, to within a hundredth, and the train gets to the end. Then give it a gentle end at the station.

```sh
zig build test --summary all
```

## Stretch

Make a jump that feels good. Real platform games cheat, and you can too: pull harder on the way down than on the way up, make the jump lower if the key is let go early, and let the player still jump up to 0.1 seconds after walking off an edge. Add them one
at a time, and write a test for each that says in numbers what has changed.
