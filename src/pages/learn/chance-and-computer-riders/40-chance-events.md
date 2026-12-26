---
title: "Chance events"
description: "Check your understanding of a chance per step, rates per race, measuring them, and the race's own random source."
group: "Chance and computer riders"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 40-chance-events
competency: "I can use seeded randomness and still test my program"
---

# Chance events

**Read first:** [Chance events](/guide/chance-and-computer-riders/40-chance-events) in the Guide. This lesson checks
you understood it.

## Recall

::: quiz A chance of 1 in 1 000 per rider per second, 8 riders, a 1 250-second race. About how many events a race?
- [ ] 1
- [ ] 0.008
- [x] 10
- [ ] 1 250

8 × 1 250 = 10 000 chances of 1 in 1 000: about 10. A chance that looks small per second can be large per race.
:::

::: quiz Why does the race take its chance events from the same seeded generator as the form?
- [ ] It's faster
- [x] So the seed replays the whole race, punctures included
- [ ] Because a race can only have one std.Random
- [ ] To make punctures rarer

Any randomness from another source (a fresh seed, the clock) would make the race impossible to replay from its seed.
:::

## Predict

```zig
fn happens(r: std.Random, chance: f64) bool {
    return r.float(f64) < chance;
}
```

::: quiz What do happens(r, 0) and happens(r, 1) return?
- [x] Always false, and always true
- [ ] Always true, and always false
- [ ] Each true half the time
- [ ] An error: chances must be between 0 and 1, exclusive

`r.float(f64)` is from 0 up to (not including) 1: never below 0, always below 1. That's what lets a test make a
puncture certain.
:::

## Fix it

`playRace` with a second generator for chance events:

```zig
var prng: std.Random.DefaultPrng = .init(seed orelse 0);
var events_prng: std.Random.DefaultPrng = .init(freshSeed(io));
if (seed != null) {
    race.applyForm(prng.random());
    race.chance = events_prng.random();
}
```

Three runs, typing seed 2 each time:

```text
winner: H (Heap)
  A punctures
winner: H (Heap)
winner: H (Heap)
```

::: quiz What's wrong?
- [x] Chance events come from a fresh seed, so the typed seed no longer replays the race: take them from the race's own generator (race.chance = prng.random())
- [ ] Two generators can't run at once
- [ ] events_prng must be declared inside the if
- [ ] freshSeed returns the same number each time

The form still replays (same winner), but the punctures differ run to run. Every random choice in a race has to
come from the one seeded generator, or a seed replays only part of it.
:::

## Build it

### Exercise

A second kind of event: a gust of headwind. Each second there's a small chance (choose it so it happens about once a
race) that a gust slows everyone to ×0.95 for 30 seconds; `Event.gust`, in the feed. Tests first: with the chance at
1, the gust starts and everyone's speed drops by 5%; after 30 steps it's back; with no random source, no gusts.

```sh
zig build test --summary all
```
