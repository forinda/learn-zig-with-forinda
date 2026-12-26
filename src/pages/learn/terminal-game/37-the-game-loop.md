---
title: "The game loop"
description: "Check your understanding of the game loop, fixed timesteps, the accumulator and its cap."
group: "A terminal game"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 37-game-loop
competency: "I can run a game loop at a fixed timestep"
---

# The game loop

**Read first:** [The game loop](/guide/terminal-game/37-the-game-loop) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz Why does the race move in fixed one-second steps instead of by each frame's real time?
- [ ] Fixed steps are faster to compute
- [x] So the race comes out the same however fast frames are drawn (a fast machine, a slow one, a stutter)
- [ ] Terminals can only draw once a second
- [ ] To use less memory

With frame-sized steps, the step size changes the result. Fixed steps make the race depend only on the race.
:::

::: quiz The machine froze for a minute. Why does the clock cap the steps per frame and drop the rest?
- [ ] To save memory
- [ ] Because the race is over by then
- [x] Running a minute's worth of steps at once would freeze the game again while it catches up
- [ ] To make the race shorter

After a stall, carrying on slightly behind real time is better than rushing through 1 200 steps in one frame.
:::

## Predict

```zig
var clock: RaceClock = .{ .speed = 5 };
var total: u32 = 0;
for (0..4) |_| total += clock.advance(0.3);
```

::: quiz What are total and clock.owed_s afterwards?
- [ ] 4 and 0.0
- [ ] 4 and 2.0
- [x] 6 and 0.0
- [ ] 8 and 0.0

Each frame owes 1.5 steps: 1 (0.5 left), 2 (0.5 + 1.5), 1 (0.5 left), 2. Six steps, nothing left over: no time lost
or invented.
:::

## Fix it

`advance` written to forget the leftover:

```zig
while (self.owed_s >= 1 and steps < self.max_steps) : (steps += 1) self.owed_s -= 1;
self.owed_s = 0;
return steps;
```

```text
1/1 loop.test.real time becomes whole race steps, and the rest carries over...expected 2, found 1
FAIL (TestExpectedEqual)
```

The test "the race ends the same however fast frames are drawn" doesn't fail: it never finishes.

::: quiz What's wrong, and why does the frame-rate test hang?
- [x] The leftover must carry over to the next frame; at 60 frames a second each frame owes a third of a step, so with it thrown away, no step ever runs
- [ ] max_steps is too small
- [ ] owed_s should be an integer
- [ ] The clock should be paused

Drop only the backlog past the cap (`if (steps == self.max_steps) self.owed_s = 0;`). The leftover of less than one
step is what makes small frames add up to steps.
:::

## Build it

### Exercise

Show the frame rate: count frames in the loop and, once a second of real time, put "fps 30" (or whatever it
measured) in the frame's top-right corner. Keep the counting testable: a small `FrameCounter` with
`tick(real_s) ?u32` that returns the count when a second has passed. Tests first: 30 ticks of 1/30 s report 30;
nothing is reported before a second; a long frame (2 s) reports 1.

```sh
zig build test --summary all
```
