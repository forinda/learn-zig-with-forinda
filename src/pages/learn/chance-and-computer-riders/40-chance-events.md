---
title: "Chance events"
description: "Check your understanding of a chance per step, rates per race, measuring them, and the race's own random source."
group: "Chance and computer riders"
order: 2
layout: /src/layouts/lesson.tscl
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

`playRace` with the generator declared inside the `if`:

```zig
if (seed) |s| {
    var prng: std.Random.DefaultPrng = .init(s);
    race.applyForm(prng.random());
    race.chance = prng.random();
}
```

It compiles, and the race's punctures come from garbage: sometimes none, sometimes a crash.

::: quiz What's wrong?
- [x] prng ends with the if block, and race.chance still points at it: the generator must be declared where it lives as long as the race
- [ ] applyForm and chance can't share a generator
- [ ] prng.random() must be called once and copied
- [ ] std.Random can't be stored in a struct

`std.Random` is a handle that points at its generator. When the block ends, the generator's memory is gone, and the
race goes on using it: a dangling pointer, the same mistake as returning a slice of a local array.
:::

## Build it

### Exercise

A second kind of event: a gust of headwind. Each second there's a small chance (choose it so it happens about once a
race) that a gust slows everyone to ×0.95 for 30 seconds; `Event.gust`, in the feed. Tests first: with the chance at
1, the gust starts and everyone's speed drops by 5%; after 30 steps it's back; with no random source, no gusts.

```sh
zig build test --summary all
```
