---
title: "Riding the race"
description: "Putting Part 6 together into a game you play: a choice with a cost (effort and energy), state that changes with time, a HUD that shows what matters, and keeping the game testable."
group: "A terminal game"
order: 6
step: 38-playable
---

# Riding the race

Part 6 built the pieces: frames, keys, a loop that runs in real time. The race still rides itself: you watch your
letter go round. A game needs a **decision** that matters, something you can get wrong, and a way to see how it's
going. This page adds one small mechanic, effort and energy, and a line on screen that shows it. No new Zig: it's
about putting what you know together.

## A choice with a cost

A choice with no cost isn't a choice: if riding harder were free, you'd always ride harder. So effort spends
something, and running out of it hurts.

| Effort | Speed | Energy each second |
|---|---|---|
| 1 | ×0.90 | +1.0 |
| 2 | ×0.95 | +0.5 |
| 3 (steady) | ×1.00 | 0 |
| 4 | ×1.05 | −0.5 |
| 5 | ×1.10 | −1.5 |

Flat out empties a full tank in about a minute of race time; at zero, the effort drops to steady and you have to
ease off to get any back. Where to spend it (the climb? the last kilometre?) is the decision.

Tables like these are **data**, not code: two arrays the game looks things up in. Changing the balance means changing
numbers, not logic, and a test can check the rules without caring about the exact values.

```zig
const effort_factor = [5]f64{ 0.9, 0.95, 1.0, 1.05, 1.1 };
const energy_per_s = [5]f64{ 1.0, 0.5, 0, -0.5, -1.5 };
```

## State that changes with time

Energy changes every race step, by its rate times the step's length. `std.math.clamp` keeps it between 0 and 100,
and the rule for running out sits right next to it:

```zig
self.energy = std.math.clamp(self.energy + energy_per_s[self.effort - 1] * dt, 0, 100);
if (self.energy == 0 and self.effort > 3) self.effort = 3;
```

Because it changes per race step, not per frame, it's part of the fixed timestep: the same keys at the same race
moments give the same race, at any speed.

## Show what matters

The player needs a few numbers, not all of them: effort, energy, place, and the gap. One line, under the header:

```text
effort ####.  energy =====     |  P2 -15 m
```

Bars read faster than numbers (`####.` is effort 4 of 5), and the place and gap answer "am I winning?". The HUD is
written by a function that takes a writer, so a test can check it into a fixed buffer, exactly as the race card was
in Part 1.

## Keep it testable

The game is now interactive, and none of its rules need a terminal to test: effort and energy are methods on
`Rider`, the HUD writes to any writer, the clock takes real time as a number, the decoder takes bytes. The
terminal-only code (raw mode, sleeping, reading keys) is a thin layer around them. That's the shape to keep: logic
in plain functions, the outside world at the edges.

::: tip Try it
Play Linker Loop as rider A three ways: steady all the way; flat out from the start; steady until "1 km to go", then
flat out. Which finishes best? Then try the same on Compile Pass, with its climb.
:::

## In the game

The effort and energy table, at the top of `race.zig`, and the two new `Rider` fields:

<<< @/code/steps/38-playable/src/race.zig#effort

<<< @/code/steps/38-playable/src/race.zig#effort-fields

Speed takes effort into account:

<<< @/code/steps/38-playable/src/race.zig#speed-on

and energy is spent every step:

<<< @/code/steps/38-playable/src/race.zig#spend

<<< @/code/steps/38-playable/src/race.zig#spend-step

In the game loop, the up and down arrows change your effort:

<<< @/code/steps/38-playable/src/main.zig#effort-keys

and the HUD goes on the frame's second line:

<<< @/code/steps/38-playable/src/main.zig#hud

The tests:

<<< @/code/steps/38-playable/src/race.zig#effort-tests

<<< @/code/steps/38-playable/src/main.zig#hud-tests

Everyone else rides at a steady effort, so without your keys the race is the one you know; with the output in a file,
or with no terminal, it's unchanged. Run it in a terminal (or copy `code/steps/38-playable`) and ride Linker Loop
flat out from the start as A: you lead by the second kilometre, run out of energy, and finish fourth.

```text
Linker Loop  km 2  3:39  60x
effort ####.  energy           |  P1 +0 m
```

The game's files (`race.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/38-playable/src/main.zig [main.zig]
<<< @/code/steps/38-playable/src/race.zig [race.zig]
<<< @/code/steps/38-playable/src/loop.zig [loop.zig]
<<< @/code/steps/38-playable/src/keys.zig [keys.zig]
<<< @/code/steps/38-playable/src/terminal.zig [terminal.zig]
<<< @/code/steps/38-playable/src/screen.zig [screen.zig]
<<< @/code/steps/38-playable/src/road.zig [road.zig]
<<< @/code/steps/38-playable/src/course.zig [course.zig]
<<< @/code/steps/38-playable/src/field.zig [field.zig]
<<< @/code/steps/38-playable/src/text.zig [text.zig]
<<< @/code/steps/38-playable/src/input.zig [input.zig]
<<< @/code/steps/38-playable/src/map.zig [map.zig]
<<< @/code/steps/38-playable/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/38-playable.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal-game/38-riding-the-race) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
