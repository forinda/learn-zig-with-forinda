---
title: "Frames"
description: "Check your understanding of frames from the clock, loops that go there and back, onion skin, and one tall sheet."
group: "Pixel art"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 36-frames
competency: "I can draw something that moves in a few frames, and play them at the same speed on any computer"
---

# Frames

**Read first:** [Frames](/maths/pixel-art/36-frames) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does the program ask the clock which frame to show, and not go one on each time it draws?
- [ ] The clock is faster
- [x] Otherwise the film runs faster on a faster computer
- [ ] Otherwise it couldn't go back
- [ ] It saves memory

What you should see depends on the time that has passed, and not on how often somebody looked.
:::

::: quiz Five frames, there and back. After how many does it repeat?
- [ ] 5
- [ ] 10
- [x] 8
- [ ] 9

2 · (5 - 1) = 8. The first and the last come once on each trip, and the three in the middle twice.
:::

::: quiz What is onion skin for?
- [ ] It makes the film smoother when it runs
- [ ] It mixes two frames into one new frame
- [ ] It saves you from drawing the middle frame
- [x] You see the frame before while you draw the next one, so that the two fit

It's only there to look at. Nothing of it ends up in the picture.
:::

::: quiz Why did `history.zig` not have to change, although there are many frames now?
- [x] All frames are on one tall sprite, and for the history that's just a larger picture
- [ ] Each frame has a history of its own
- [ ] Undo only works in the first frame
- [ ] The frames aren't pixels

A frame is a window onto the sheet. Whoever compares the whole sheet sees the changes in all frames.
:::

## Predict

```zig
// Four frames, 50 milliseconds each, and the clock says 230.
std.debug.print("{d} {d}", .{
    frameAt(.round, 4, 50, 230),
    frameAt(.back_and_forth, 4, 50, 230),
});
```

::: quiz What does it print?
- [ ] `4 4`
- [x] `0 2`
- [ ] `0 1`
- [ ] `1 3`

230 / 50 is 4, rounded down. Round: 4 % 4 is 0. There and back: a trip is 6 long, and the smaller one of 4 and 6 - 4 is 2.
:::

## Fix it

```zig
.back_and_forth => {
    const all = 2 * count;
    const i = shown % all;
    return @min(i, all - i);
},
```

```text
error: 'film.test.round, and there and back' failed:
       expected 1, found 3
```

::: quiz With three frames, the program now asks for one that doesn't exist. What's wrong?
- [ ] `@min` should be `@max`
- [ ] `shown` has to start at 1
- [x] A trip is `2 * (count - 1)` long, because the frames count from 0 to `count - 1`
- [ ] `all - i` should be `all - i - 1`, and nothing else

With 2 · 3 = 6, the place 3 in the trip gives the smaller one of 3 and 3. But there are only the frames 0, 1 and 2.
:::

## Build it

### Exercise

Not every frame should stay equally long. A jump hangs in the air for a moment, and lands fast. Give each frame its own time: `+` and `-` change the frame you're in, and not all of them.

Tests first, for a function that gets a list of times and what the clock says: with equal times it's the same as `frameAt`, a frame that stays twice as long is seen twice as often, and just before and just after a change you see the right one.

```sh
zig build test --summary all
```

## Stretch

Sprites for a whole team: write a function that takes a palette and a mark, and returns a palette with another colour for that mark. Then let five riders pass, each in another jersey, and with the [hues](/maths/colour/25-lightness-strength-and-hue) spread evenly round the circle.
