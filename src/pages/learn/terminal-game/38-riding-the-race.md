---
title: "Riding the race"
description: "Check your understanding of effort and energy, state that changes per step, the HUD and keeping a game testable, then build a time trial."
group: "A terminal game"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 38-playable
competency: "I can run a game loop at a fixed timestep"
---

# Riding the race

**Read first:** [Riding the race](/guide/terminal-game/38-riding-the-race) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz Why is energy spent per race step, and not per frame?
- [ ] Frames are too short to measure
- [x] So it's part of the fixed timestep: the same keys at the same race moments give the same race at any speed
- [ ] To save memory
- [ ] Because energy is shown in the HUD

Anything that changes the race belongs in the race's step. Frames only draw and read keys.
:::

::: quiz Why are the speed and energy numbers in two arrays rather than in an if/else chain?
- [ ] Arrays are faster than if/else
- [x] They're data: balancing the game means changing numbers, and the logic stays the same
- [ ] Zig doesn't allow if/else with floats
- [ ] So the HUD can print them

The rules (look up the effort's numbers, clamp, ease off at zero) don't change when the balance does.
:::

## Predict

```zig
var rider: Rider = .{ .name = 'A', .speed_mps = 10, .effort = 4, .energy = 3 };
for (0..10) |_| rider.spend(1);
std.debug.print("{d} {d}\n", .{ rider.effort, rider.energy });
```

::: quiz What does it print?
- [ ] 4 0
- [x] 3 0
- [ ] 4 -2
- [ ] 3 2

Effort 4 spends 0.5 a second: after 6 seconds the energy is 0 and the effort drops to steady, which spends nothing.
`clamp` keeps it from going below 0.
:::

## Fix it

```zig
self.energy = std.math.clamp(self.energy + energy_per_s[self.effort] * dt, 0, 100);
```

```text
1/1 race.test.the top effort burns energy, and at zero you have to ease off...thread 892884 panic: index out of bounds: index 5, len 5
```

::: quiz What's the fix?
- [x] energy_per_s[self.effort - 1]: efforts are 1 to 5, the array's indexes 0 to 4
- [ ] Make the array six long
- [ ] Clamp the effort to 4
- [ ] Use @min(self.effort, 4) as the index

Efforts count from 1, arrays from 0. A sixth entry would hide the bug, with every effort reading the next one's
numbers; clamping would make effort 5 behave like 4.
:::

## Build it

### Exercise

A sprint key: `s` gives a burst at ×1.2 speed for 10 race seconds, costing 25 energy up front, and only when you
have 25 to spend. Put the rule in `Rider` (`fn sprint(self: *Rider) bool`, returning whether it started, and a
`sprint_s_left` field the step counts down), not in the key handling. Tests first: a sprint with 30 energy starts
and leaves 5; with 20 it doesn't start; after 10 steps the speed is back to the effort's.

```sh
zig build test --summary all
```

## Stretch

**Part 6's challenge: a time trial.** You alone on the road against the clock: pick a course, ride it with your
effort and energy, and see your time. Keep the session's best time for each course and show it in the HUD as a
target ("best 18:42, you're 12 s ahead").

- A test that a time trial with no keys pressed gives the same time every run.
- A test for the best-time rule: a slower ride doesn't replace it, a faster one does.
- The terminal layer stays thin: the rules are testable without one.

Any time trial that plays in a terminal, plays (or skips cleanly) without one, and passes the tests counts.
