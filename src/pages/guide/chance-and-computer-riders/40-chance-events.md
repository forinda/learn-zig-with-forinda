---
title: "Chance events"
description: "Things that happen now and then: a chance per step, how often that comes out per race, rare events, measuring the rate, and keeping chance in the race's own random source."
group: "Chance and computer riders"
order: 2
step: 40-chance-events
---

# Chance events

Form makes each race a little different from the start. Racing is also full of moments nobody planned: a puncture
on the descent, a crash in the bunch. A few of those, rare enough to be a surprise, make a race worth watching. The
question is how to make something happen "now and then", and how to know it happens as often as you meant.

## A chance each step

The race moves a second at a time, so "now and then" becomes "each second, with a small chance":

```zig
pub fn happens(r: std.Random, chance: f64) bool {
    return r.float(f64) < chance;
}
```

`r.float(f64)` is spread evenly from 0 to 1, so it's below `0.01` one time in a hundred. A chance of 0 never
happens, 1 always does, which is handy in tests.

## From each step to each race

A chance per second turns into a rate per race by multiplying: with `p` per second and `n` seconds, you expect
`n × p` events. The game's punctures, 1 in 20 000 per rider per second, 8 riders for about 1 300 seconds:
10 400 chances of 1 in 20 000, so 0.52 punctures a race expected, and a 41% chance of at least one. One rider over a
whole race: 0.065.

About one puncture every two races, and any one rider punctures in about one race in sixteen: rare enough to be a
surprise, common enough to see. (The chance of at least one is `1 - (1 - p)^n`: a little less than `n × p`, because
two punctures in one race count once.)

Pick the rate per race you want, then divide by how many chances there are. A chance that "looks small" per step
can be huge per race: 1 in 100 per rider per second would be 100 punctures a race.

## Measure it

Rates are easy to get wrong by a factor of ten. Count:

```text
punctures in 20 races: 10
```

and test it, with a tolerance (randomness never gives exactly the expected number):

```zig
var hits: u32 = 0;
for (0..100_000) |_| if (happens(r, 0.01)) { hits += 1; };
try std.testing.expect(hits > 900 and hits < 1100);
```

## The race's own random source

Chance events take their numbers from the same seeded generator as the form, so a seed still replays the whole race,
punctures included. Two rules keep that true:

- Every random choice in the race comes from that one generator, in the same order every time: never from a fresh
  seed or the clock in the middle of a race.
- The generator lives as long as the race: `race.chance` is a `std.Random`, a handle pointing at the generator,
  so the generator must outlive it ([Pointers](/guide/terminal-game/34-pointers)).

::: tip Try it
Set the puncture chance to 1 in 2 000 and count punctures over 20 races. Then 1 in 200 000. Which feels right to
watch?
:::

## Which chance when

| You want | Do | Because |
|---|---|---|
| something now and then over time | a chance per step | it can happen any second |
| exactly one of several outcomes | `weightedIndex` | one choice, weighted |
| a fixed number of events, at random moments | pick the moments up front | the count never varies |
| replayable chance | the race's one seeded generator | a seed replays everything |

## In the game

Punctures. `race.zig` gains the chance and its cost:

<<< @/code/steps/40-chance-events/src/race.zig#happens

`Race` holds where chance comes from (none in the tests' races, so they're unchanged) and how likely a puncture is:

<<< @/code/steps/40-chance-events/src/race.zig#chance-fields

and each step, each rider still racing rolls; a punctured rider stands still for 20 seconds (`Rider.stopped_s`), and
`Event` gains `puncture`:

<<< @/code/steps/40-chance-events/src/race.zig#chance-step

In `playRace`, the generator now outlives the form, because the race keeps using it:

<<< @/code/steps/40-chance-events/src/main.zig#rng

and a puncture goes into the feed and the commentary:

<<< @/code/steps/40-chance-events/src/main.zig#puncture-event

The tests (with the chance set to 1, a puncture is certain):

<<< @/code/steps/40-chance-events/src/race.zig#chance-tests

Run it with a few seeds (or copy `code/steps/40-chance-events`); about every other race:

```text
  G punctures
...
  20:23  Generic punctures
```

The game's files (`race.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/40-chance-events/src/main.zig [main.zig]
<<< @/code/steps/40-chance-events/src/race.zig [race.zig]
<<< @/code/steps/40-chance-events/src/loop.zig [loop.zig]
<<< @/code/steps/40-chance-events/src/keys.zig [keys.zig]
<<< @/code/steps/40-chance-events/src/terminal.zig [terminal.zig]
<<< @/code/steps/40-chance-events/src/screen.zig [screen.zig]
<<< @/code/steps/40-chance-events/src/road.zig [road.zig]
<<< @/code/steps/40-chance-events/src/course.zig [course.zig]
<<< @/code/steps/40-chance-events/src/field.zig [field.zig]
<<< @/code/steps/40-chance-events/src/text.zig [text.zig]
<<< @/code/steps/40-chance-events/src/input.zig [input.zig]
<<< @/code/steps/40-chance-events/src/map.zig [map.zig]
<<< @/code/steps/40-chance-events/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/40-chance-events.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/chance-and-computer-riders/40-chance-events) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
