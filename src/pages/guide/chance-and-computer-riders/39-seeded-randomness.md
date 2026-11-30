---
title: "Seeded randomness"
description: "Pseudo-random numbers from a seed: std.Random, floats and ranges, shuffling, weighted choices, where a seed comes from, and replaying a race from its seed."
group: "Chance and computer riders"
order: 1
step: 39-seeded-random
---

# Seeded randomness

Every race on Compile Pass ends the same way: Heap wins in 21:43. That made everything so far easy to test, and
it makes the game dull: once you've seen it, you've seen it. Real riders have good days and bad days. The game
needs a little chance, without losing what made it testable: a race you can play again exactly, when you want to.

<img class="lesson-art" src="/art/agama-chance.svg" alt="Agama, the course's lizard, rolling a die beside the road" width="400" height="300" />

## Numbers that look random, from a seed

A computer can't toss a coin. A **pseudo-random number generator** (PRNG) does something it can: from a starting
number, the **seed**, it computes a long sequence of numbers that look random, with no pattern you could spot. The
same seed always gives the same sequence.

```zig
var prng: std.Random.DefaultPrng = .init(seed);
const r = prng.random(); // a std.Random: what every random function takes
```

The generator holds the state (where it is in the sequence); `r` is a handle to it that random functions use. Keep
the generator alive as long as anything uses `r`.

## What you can ask for

```zig
r.float(f64)                         // from 0 up to (not including) 1
r.intRangeAtMost(u8, 1, 6)           // a die: 1 to 6, both included
r.shuffle(u8, &order)                // the items in a random order
r.weightedIndex(u32, &.{ 1, 1, 8 })  // 0, 1 or 2, with 2 eight times as likely as each other
```

Three runs, seeds 42, 42 and 7:

```text
seed 42: 0.926 3 DBAC 2
seed 42: 0.926 3 DBAC 2
seed 7: 0.463 3 ABDC 2
```

The same seed, the same everything. That's the point: randomness you can repeat.

A random value in a range you choose is a float scaled and shifted: `0.96 + r.float(f64) * 0.08` is anything from
0.96 up to 1.04.

## Where a seed comes from

To get a different race each time, the seed itself must differ each time. The system has truly unpredictable bytes
(from hardware noise), and `io.random` fills a buffer with them:

```zig
var bytes: [8]u8 = undefined;
io.random(&bytes);
const seed = std.mem.readInt(u64, &bytes, .little);
```

```text
a fresh seed: 6572747699326929821
```

Why not use those bytes for everything? They're slower, and they can't be repeated. A fresh seed once, then a
fast, repeatable generator from it, gives both: a new race every time, and any race replayable from its seed.
(`DefaultPrng` is for games and simulations, not secrets: its numbers can be predicted by anyone who sees enough of
them. For keys and passwords, use `io.random` directly, or a cryptographic generator, `std.Random.DefaultCsprng`,
seeded from it.)

### Print the seed

A random bug you can't reproduce is a bug you can't fix. So the game prints the seed it used, and takes one typed
at the start. "Heap crashed at km 7 with seed 830396774803573496" becomes a race anyone can play again.

::: tip Try it
Shuffle the riders' letters A to H with seed 1, then with a fresh seed each run. Then write a test that the seed-1
shuffle is always the same, and another that every letter is still there after a shuffle.
:::

## Which randomness when

| You need | Use | Because |
|---|---|---|
| a game or simulation that can be replayed | a PRNG with a seed you keep | same seed, same run |
| a different run each time | a fresh seed (`io.random`), printed | new, and still replayable |
| tests | a fixed seed | the same result every time the test runs |
| secrets (keys, tokens) | `io.random`, or `std.Random.DefaultCsprng` seeded from it | unpredictable, even to someone watching |

What goes wrong with the wrong one: a seed taken from the clock and never printed makes every bug report
unrepeatable; a PRNG used for secrets can be predicted; tests with fresh seeds pass and fail at random.

## In the game

Riders get a **form of the day**: each race, each rider's speeds are scaled by something from 0.96 to 1.04. A few
percent, enough that Heap doesn't always win. In `Race`:

<<< @/code/steps/39-seeded-random/src/race.zig#form

In `main`, after the course question, a seed: typed, or fresh, and printed either way:

<<< @/code/steps/39-seeded-random/src/main.zig#seed

<<< @/code/steps/39-seeded-random/src/main.zig#fresh-seed

Each race of the season gets its own seed (`seed +% race_no`: `+%` adds without an overflow panic, wrapping round),
and `playRace` applies the form when it has one:

<<< @/code/steps/39-seeded-random/src/main.zig#form-use

Without a seed (the tests' races), there's no form: the race you know. The new tests:

<<< @/code/steps/39-seeded-random/src/race.zig#form-tests

Run it (or copy `code/steps/39-seeded-random`), and type a seed:

```text
Seed? (Enter for a random one) 42
seed 42
...
winner: D (Defer)
```

Seed 42 again gives Defer again; seed 7 gives Generic; Enter gives a new seed, and a new race.

The game's files (`race.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/39-seeded-random/src/main.zig [main.zig]
<<< @/code/steps/39-seeded-random/src/race.zig [race.zig]
<<< @/code/steps/39-seeded-random/src/loop.zig [loop.zig]
<<< @/code/steps/39-seeded-random/src/keys.zig [keys.zig]
<<< @/code/steps/39-seeded-random/src/terminal.zig [terminal.zig]
<<< @/code/steps/39-seeded-random/src/screen.zig [screen.zig]
<<< @/code/steps/39-seeded-random/src/road.zig [road.zig]
<<< @/code/steps/39-seeded-random/src/course.zig [course.zig]
<<< @/code/steps/39-seeded-random/src/field.zig [field.zig]
<<< @/code/steps/39-seeded-random/src/text.zig [text.zig]
<<< @/code/steps/39-seeded-random/src/input.zig [input.zig]
<<< @/code/steps/39-seeded-random/src/map.zig [map.zig]
<<< @/code/steps/39-seeded-random/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/39-seeded-random.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/chance-and-computer-riders/39-seeded-randomness) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
