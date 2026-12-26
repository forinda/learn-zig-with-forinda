---
title: "Making it faster"
description: "Check your understanding of fixing what a profile finds, a better algorithm before faster code, splitting work over cores, and keeping results identical."
group: "Shipping"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 65-faster
competency: "I can measure a program and speed it up where it matters"
---

# Making it faster

**Read first:** [Making it faster](/guide/shipping/65-making-it-faster) in the Guide. This lesson checks you understood it.

## Recall

::: quiz Why did the punctures change from one random draw per second to one per puncture?
- [ ] The old way gave the wrong odds
- [x] Asking "how many seconds until?" once gives the same odds as asking "now?" every second, with about ten thousand fewer random numbers a race
- [ ] Random numbers can't be used inside a loop
- [ ] To make every race the same

A geometric distribution turns one uniform number into the wait.
:::

::: quiz Why can each stats task count into its own Tally without a mutex?
- [ ] Mutexes don't work in Group tasks
- [x] Each task writes only its own tally, so nothing is shared while they run; the tallies are added up after await
- [ ] Integers are always safe to share
- [ ] The tasks run one after another

Sharing one tally would need a lock, and the tasks would queue for it.
:::

::: quiz Six cores made stats 5.4 times faster, and twelve threads only 5.9. Why not twelve times?
- [ ] The test machine was busy
- [x] The twelve threads are two per core, sharing each core's arithmetic units; and part of the work (starting tasks, adding up, printing) doesn't split
- [ ] Group only uses six threads
- [ ] Amdahl's law forbids more than 6

The part that runs on one core caps the speedup, however many cores there are.
:::

## Predict

```zig
const left: u32 = 0;
std.debug.print("{d} {d}\n", .{ left -| 1, @as(u32, 5) -| 1 });
```

::: quiz What does it print?
- [ ] It panics: integer overflow
- [ ] 4294967295 4
- [x] 0 4
- [ ] -1 4

`-|` saturates: it stops at the type's smallest value instead of overflowing. `-` would panic in a safe build.
:::

## Fix it

Starting the tasks:

```zig
group.async(io, countRange, .{ first, end, tallies[i] });
```

```text
src/stats.zig:47:59: error: expected type '*stats.Tally', found 'stats.Tally'
src/stats.zig:9:15: note: struct declared here
```

::: quiz What's wrong?
- [ ] countRange can't be used with async
- [x] countRange writes into the tally, so it takes a pointer: pass `&tallies[i]`, the task's own tally in the array
- [ ] Tally needs to be `pub`
- [ ] The arguments must be a struct, not a tuple

A copy would be counted into and thrown away; the pointer is how the count comes back.
:::

## Build it

### Exercise

Season standings in parallel: `stats --season` simulates 1000 seasons (a season is the game's courses raced in turn,
`sim/season.zig`) split over every core, and prints how often each rider won the season. Each season its own seed,
each task its own counts. Tests first: the counts are the same for 1, 3 and 12 tasks.

```sh
zig build test --summary all
```
