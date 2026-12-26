---
title: "Seeded randomness"
description: "Check your understanding of seeds, std.Random, fresh seeds and replaying."
group: "Chance and computer riders"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 39-seeded-random
competency: "I can use seeded randomness and still test my program"
---

# Seeded randomness

**Read first:** [Seeded randomness](/guide/chance-and-computer-riders/39-seeded-randomness) in the Guide. This lesson
checks you understood it.

## Recall

::: quiz Why does the game print its seed?
- [ ] So players can see how random the race is
- [x] So any race, a bug included, can be played again exactly
- [ ] Because io.random needs it
- [ ] To make the race fairer

The same seed gives the same race. A printed seed turns "something odd happened once" into a race anyone can replay.
:::

::: quiz Which source should a test use?
- [x] A PRNG with a fixed seed
- [ ] A fresh seed from io.random
- [ ] The clock
- [ ] std.Random.DefaultCsprng seeded from io.random

A fixed seed gives the same numbers every run, so the test gives the same result every run.
:::

## Predict

```zig
var a: std.Random.DefaultPrng = .init(5);
var b: std.Random.DefaultPrng = .init(5);
const x = a.random().intRangeAtMost(u8, 1, 6);
const y = b.random().intRangeAtMost(u8, 1, 6);
const z = a.random().intRangeAtMost(u8, 1, 6);
std.debug.print("{} {}\n", .{ x == y, x == z });
```

::: quiz What does it print?
- [x] true false
- [ ] true true
- [ ] false false
- [ ] false true

`y` is the first roll from the same seed as `x`, so it's the same. `z` is `a`'s *second* roll, a different number in
the sequence (it could have matched by chance, one time in six; with seed 5 it doesn't).
:::

## Fix it

```zig
var prng: std.Random.DefaultPrng = .init(42);
const r = prng.random();
const roll = r.intRangeAtMost(1, 6);
```

```text
fx.zig:5:19: error: member function expected 3 argument(s), found 2
```

::: quiz What's the fix?
- [x] r.intRangeAtMost(u8, 1, 6): the first argument is the type of number you want
- [ ] r.intRangeAtMost(1, 6, u8)
- [ ] prng.intRangeAtMost(1, 6)
- [ ] @as(u8, r.intRangeAtMost(1, 6))

Random functions take the type first, so the same function gives a `u8`, an `i32` or a `usize`. (The "3 arguments"
counts `r` itself.)
:::

## Build it

### Exercise

Shuffle the start order: today all riders start at metre 0, side by side. Give each rider a start position from
a shuffled order (rider in place `i` starts at `-2 * i` metres, behind the line), from the race's seed. Tests first:
with seed 1 the order is always the same; every rider is in the order exactly once; without a seed, the order is
A to H as before.

```sh
zig build test --summary all
```
