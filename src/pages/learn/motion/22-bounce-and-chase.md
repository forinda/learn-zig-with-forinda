---
title: "Bounce and chase"
description: "Check your understanding of bounces that lose speed, coming to rest, hunters that can only turn so fast, and aiming ahead."
group: "Motion"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 22-bounce-and-chase
competency: "I can make balls that come to rest and enemies that hunt, and choose how hard they are to escape"
---

# Bounce and chase

**Read first:** [Bounce and chase](/maths/motion/22-bounce-and-chase) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A ball keeps half of its speed at each bounce. How high does it get, compared with the time before?
- [ ] Half as high
- [x] A quarter as high
- [ ] Three quarters as high
- [ ] Just as high, but more slowly

The height goes with the speed times itself, and 0.5 × 0.5 is 0.25.
:::

::: quiz A box on the floor trembles all the time. What's missing?
- [ ] More pull
- [ ] A larger `keep`
- [ ] Shorter steps
- [x] A speed below which it lies still

Each hop is smaller than the one before, but never 0. Somebody has to say "that's enough".
:::

::: quiz You make a hunter faster, and leave its agility as it is. What happens to its tightest circle?
- [x] It gets larger
- [ ] It gets smaller
- [ ] It stays the same
- [ ] It becomes a straight line

The radius is the speed divided by the agility. It covers more ground while it turns.
:::

::: quiz Why does the hunter aim ahead of a moving target?
- [ ] It looks better
- [ ] It can turn faster that way
- [x] By the time it gets there, the target will have moved on
- [ ] It has to stay outside its own circle

It aims at the place where the target will be, after about distance / speed seconds.
:::

## Predict

```zig
const s = rebound(.{ .x = -5, .y = 2 }, .{ .x = 1, .y = 0 }, 0.4);
```

::: quiz A ball hits a wall on its left. What's its speed afterwards?
- [ ] 5, 2
- [ ] 2, 0.8
- [ ] -2, 2
- [x] 2, 2

Into the wall go 5, and 0.4 of that comes back out: 2 to the right. The 2 upwards is along the wall, so it stays.
:::

## Fix it

```zig
const wanted = direction.towards(hunter.at, target) - hunter.looks;
```

```text
error: 'chase.test.it turns the short way round, across the back' failed:
       actual 2.9, not within absolute tolerance 0.0001 of expected 3.1
```

::: quiz The hunter looks at 3 radians, and the target is at -2.94. It turns the wrong way. Why?
- [ ] The agility is too small
- [ ] The angle to the target is wrong
- [x] The angles jump from pi to -pi there, so the plain difference goes the long way round
- [ ] It should be `looks` minus the angle

-2.94 - 3 is nearly a whole turn to the right, and to the left it's only 0.34. `direction.turn` finds the short way. In a game you'd see it only when the target is to the left of the hunter, and that makes such bugs hard to find.
:::

## Build it

### Exercise

A small game to finish the stage. You're the `@`, steered with the keys, and hunters come from the edges. Some are slow and turn quickly, and some are fast and turn slowly. There are balls lying about: run into one, and it bounces off through the hunters. Each second you survive is a point.
Tests first: a player who stands still is always caught by a hunter that starts far enough away, a player in the middle of a hunter's circle isn't, and no ball ever leaves the room or trembles.

```sh
zig build test --summary all
```

## Stretch

Make a jump that feels good. Real platform games cheat, and you can too: pull harder on the way down than on the way up, make the jump lower if the key is let go early, and let the player still jump up to 0.1 seconds after walking off an edge. Add them one
at a time, and write a test for each that says in numbers what has changed.
