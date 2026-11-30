---
title: "Computer riders"
description: "Riders who decide for themselves: rules checked in order, a small state machine, holding a state until a condition changes, a little chance so they're not predictable, and keeping it testable."
group: "Chance and computer riders"
order: 3
step: 41-computer-riders
---

# Computer riders

You can ride harder on the climb and save energy for the finish. Everyone else rides at one steady effort, all race:
easy to beat once you know it. A race comes alive when the others make choices too. That doesn't take a clever
artificial intelligence: a handful of plain rules, checked every second, already looks like riders thinking.

## Rules, in order

Each second, a computer rider asks a few questions, in order, and the first that applies decides what it does:

```zig
pub fn choosePlan(rider: Rider, terrain: Terrain, to_go_m: f64) Plan {
    if (rider.energy < 20) return .recover;                                   // empty: ease off
    if (rider.plan == .recover and rider.energy < 60) return .recover;        // stay easy until properly back
    if (to_go_m < 1000) return .attack;                                       // the last kilometre: everyone goes
    if (terrain == .climb and rider.keen and rider.energy > 50) return .attack; // keen riders go uphill
    return .steady;
}
```

**Order matters**: an empty rider recovers even in the last kilometre, because that rule comes first. Reading the
rules top to bottom is reading the rider's priorities.

A function like this takes everything it needs as parameters and changes nothing: easy to test, one rule at a time.

## A small state machine

The answer is one of three **plans**, an enum, and each plan is an effort:

```mermaid
flowchart TB
    steady["steady (3)"] -- "a climb, keen, energy over 50; or the last km" --> attack["attack (5)"]
    attack -- "energy under 20" --> recover["recover (2)"]
    steady -- "energy under 20" --> recover
    recover -- "energy back over 60" --> steady
```

That's a **state machine**: a few states, and rules for moving between them. The second rule is what makes it a
machine and not just a reaction: a recovering rider *stays* recovering until it's back to 60, instead of going
straight back to attacking at 21 and running out again a few seconds later. Holding a state until a different
condition is met (60 to leave, 20 to enter) is called **hysteresis**; without it, riders flicker between plans every
second.

## A little chance

If every keen rider were the same rider every race, you'd learn who attacks. So each race, each rider is keen or not
by chance, about 4 riders in 10, decided with the form of the day from the race's seed:

```zig
rider.keen = happens(r, 0.4);
```

Different attackers each race, and the same seed still replays the same attacks.

## Keep the player special

Computer riders change their own effort; yours is still yours. The rules only run for riders with
`rider.computer == true`, which is everyone but you, and only in a seeded race (the tests' races stay as they were).

::: tip Try it
Change the last-kilometre rule to `to_go_m < 2000` and race a few seeds. Then move the "empty" rule below it. What
happens to riders who arrive at the last 2 km with no energy?
:::

## Which decision-making when

| You need | Use | Because |
|---|---|---|
| a few behaviours, chosen by the situation | rules in order | readable, testable, enough for most games |
| behaviour that persists until something changes | a state machine with hysteresis | no flickering |
| variety between runs | a little seeded chance in the rules' inputs | unpredictable, still replayable |
| many interacting goals, planning ahead | far more machinery (utility scores, search) | beyond a light game: not here |

## In the game

The plans and the rules, in `race.zig`:

<<< @/code/steps/41-computer-riders/src/race.zig#plan

`Rider` gains whether the computer rides it, its plan, and its mood for the day:

<<< @/code/steps/41-computer-riders/src/race.zig#plan-fields

Each step, before a computer rider moves, it chooses:

<<< @/code/steps/41-computer-riders/src/race.zig#plan-step

`applyForm` also decides who's keen (`rider.keen = happens(r, 0.4)`), and `playRace` hands everyone but you to the
computer:

<<< @/code/steps/41-computer-riders/src/main.zig#computers

The tests check each rule on its own, and a whole seeded race:

<<< @/code/steps/41-computer-riders/src/race.zig#plan-tests

Run it with seed 4 (or copy `code/steps/41-computer-riders`):

```text
  A takes the lead
km 5 at 9:10: leader is A, then G, D
  G takes the lead
km 6 at 11:47: leader is G, then A, E
  A takes the lead
...
   1  A  Alloc     21:25
   2  G  Generic   +51 m
   3  D  Defer     +184 m
```

The leads change on the climb, where the keen riders attack, and again when they've spent it.

The game's files (`race.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/41-computer-riders/src/main.zig [main.zig]
<<< @/code/steps/41-computer-riders/src/race.zig [race.zig]
<<< @/code/steps/41-computer-riders/src/loop.zig [loop.zig]
<<< @/code/steps/41-computer-riders/src/keys.zig [keys.zig]
<<< @/code/steps/41-computer-riders/src/terminal.zig [terminal.zig]
<<< @/code/steps/41-computer-riders/src/screen.zig [screen.zig]
<<< @/code/steps/41-computer-riders/src/road.zig [road.zig]
<<< @/code/steps/41-computer-riders/src/course.zig [course.zig]
<<< @/code/steps/41-computer-riders/src/field.zig [field.zig]
<<< @/code/steps/41-computer-riders/src/text.zig [text.zig]
<<< @/code/steps/41-computer-riders/src/input.zig [input.zig]
<<< @/code/steps/41-computer-riders/src/map.zig [map.zig]
<<< @/code/steps/41-computer-riders/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/41-computer-riders.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/chance-and-computer-riders/41-computer-riders) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
