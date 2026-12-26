---
title: "Length and direction"
description: "Check your understanding of an arrow's length, unit arrows, the arrow that points nowhere, and walking to a target."
group: "Vectors"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 08-length-and-direction
competency: "I can move things equally fast in every direction, and stop them at a target"
---

# Length and direction

**Read first:** [Length and direction](/maths/vectors/08-length-and-direction) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why is a player who holds right and up too fast?
- [ ] Two keys are read twice in each frame
- [x] The arrow 1, 1 is about 1.41 long, not 1
- [ ] The arrow 1, 1 is 2 long
- [ ] The diagonal of the screen is longer

By Pythagoras, `√(1 + 1)` is about 1.41. The keys' arrow has to be made 1 long before you multiply by the speed.
:::

::: quiz What is the unit arrow of 0, -8?
- [ ] 0, 1
- [x] 0, -1
- [ ] 0, -8
- [ ] There is none

It's 8 long, and -8 ÷ 8 is -1. It still points down, because a length is never negative.
:::

::: quiz Why does `unit` return `?Arrow` and not `Arrow`?
- [ ] The square root can fail
- [ ] The arrow may be too long
- [x] An arrow of length 0 has no direction
- [ ] So that it runs faster

There's no right answer for 0, 0, and the `?` makes the caller say what to do: stay, or keep the last direction.
:::

::: quiz A guard trembles round its post and never stands still. What's missing?
- [ ] A smaller step
- [ ] A unit arrow
- [ ] A higher frame rate
- [x] A check whether the rest of the way is shorter than a step

A smaller step or more frames only make it tremble less. If the rest is no more than a step, put the guard on the post.
:::

## Predict

```zig
const p = stepTowards(.{ .x = 1, .y = 1 }, .{ .x = 7, .y = 9 }, 5);
```

::: quiz Where is `p`?
- [ ] 6, 6
- [ ] 7, 9
- [x] 4, 5
- [ ] 1.6, 1.8

The way is 6, 8, and that's 10 long. A step of 5 is half of it: 3, 4. From 1, 1 that leads to 4, 5.
:::

## Fix it

```zig
pub fn unit(a: Arrow) ?Arrow {
    const len = a.length();
    return a.times(1 / len);
}
```

```text
error: 'vector.test.no movement has no direction' failed:
       expected null, found .{ .x = -nan, .y = -nan }
```

And the program itself stops as soon as it draws a player without a key:

```text
thread 492934 panic: index out of bounds: index 9223372036854775808, len 11
src/canvas.zig:19:21: 0x11fae7f in plot (main.zig)
        canvas.cells[@intFromFloat(row)][@intFromFloat(column)] = mark;
```

::: quiz The canvas has a check for points off the picture. Where should you fix this?
- [ ] In `plot`: compare with `nan` using `==`
- [ ] In `main`: draw only if the speed isn't 0
- [x] In `unit`: return `null` if the length is 0
- [ ] In `length`: return at least 1

That's where the `nan` is made. `nan == nan` is false, so the first answer finds nothing, and the last one would make short arrows wrong.
:::

## Build it

### Exercise

A herd. Ten sheep stand in different places, and a dog walks from post to post. Each sheep that has the dog within 2 steps goes straight away from it, and
all sheep are equally fast. Tests first: a sheep far away doesn't move, a frightened sheep moves exactly its step whatever the direction, and
a dog in the very same place as a sheep doesn't make `nan`. Which way should that sheep run? Decide, and write a test that says so.

```sh
zig build test --summary all
```

## Stretch

A curve from arrows alone. Take three points: a start, an end, and one in between that pulls. For a part `t` from 0 to 1, find the place
that's `t` of the way from the start to the middle one, and the place that's `t` of the way from the middle one to the end. Then go `t` of the way
from the first of these to the second. Draw it for 40 values of `t`. That's a **Bézier curve**, the kind that fonts and drawing programs
use. Which of the three points does it go through?

Now send the guard along it. With even steps of `t` it's faster in some places than in others: print the length of each step to see it. Can you
make it equally fast all the way, using the lengths you printed?
