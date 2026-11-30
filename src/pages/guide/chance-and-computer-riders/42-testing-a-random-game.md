---
title: "Testing a random game"
description: "Testing code whose results change: fixed seeds, many seeds, checking properties instead of exact answers, tolerances, replays, and Zig's fuzzer."
group: "Chance and computer riders"
order: 4
step: 42-many-seeds
---

# Testing a random game

Before this part, a test could say "Heap wins in 21:43", and that was that. Now the race depends on a seed: the
winner changes, punctures come and go, the computer riders attack at different moments. "It works" can't mean "this
exact result" any more. It has to mean something you can check for *every* race, and the way to check it is to run
lots of them.

## Fixed seeds: exact answers, still

A test with a fixed seed is as repeatable as before: one seed, one race, every time. That's the right tool when you
want to pin something specific (this rule fires, this event is reported):

```zig
try std.testing.expectEqual(simulate(12345), simulate(12345)); // a replay is exact
```

But one seed tests one race. A bug that only shows up in one race in fifty will pass it forever.

## Many seeds: properties, not answers

Run the game over many seeds and check what must be true of **every** race, whatever happened in it:

```zig
for (0..200) |seed| {
    const result = simulate(seed);
    try std.testing.expect(result.winner != null);                         // somebody always wins
    try std.testing.expect(result.clock_s > 0 and result.clock_s < 3600);  // and in a sane time
}
```

These are **properties**: true for any seed. Good ones for a game: it always ends, nothing goes out of range (energy,
effort, positions), the same seed always gives the same result.

### Properties of the whole set

Some things are only true across many races, with a **tolerance**:

```text
wins A-H: { 26, 30, 17, 32, 10, 21, 15, 49 }  punctures: 111
```

Over 200 seeds, every rider wins some races and nobody wins most (Heap, the fastest, wins 49: about a quarter). And
111 punctures, against 104 expected (0.52 a race). Tests check those with a margin: nobody over 120 wins, punctures
between 60 and 140. Too tight a margin and the test fails by bad luck; too loose and it can't catch a real mistake.
Because the seeds are fixed, these tests still give the same answer every run.

## Simulating without a screen

None of this works if a race needs a terminal and prints as it goes. `simulate(seed)` plays a whole race with
every rider on the computer, prints nothing, and returns what happened. That's only possible because the earlier
steps kept the rules in plain functions and the terminal at the edges ([Riding the race](/guide/terminal-game/38-riding-the-race)).

## Fuzzing, briefly

Zig has a **fuzzer** built in: a test written with `std.testing.fuzz` gets inputs the fuzzer generates and keeps
changing, steered towards code that hasn't run yet, and `zig build test --fuzz` runs it until you stop it, looking for
crashes and failed checks. Many seeds is a small, simple version of the same idea; the fuzzer is the tool for input
from outside, such as the network messages of the Networking part.

::: tip Try it
Add a property: in every race, every rider either finishes or ends behind the winner. Then break the rules on
purpose (let effort go up to 6) and see which test catches it.
:::

## Which test when

| You want to check | Use | Because |
|---|---|---|
| a specific rule or event | a fixed seed (or the chance set to 0 or 1) | exact and repeatable |
| that nothing ever breaks | many seeds, properties | finds the one race in fifty |
| how often something happens | many seeds, a count with a tolerance | rates are statistics |
| that a seed replays | the same seed twice, compared | determinism |
| input from outside (files, the network) | a fuzzer | inputs no one would think of |

## In the game

`sim.zig`, a new file: a whole race from a seed, nothing printed:

<<< @/code/steps/42-many-seeds/src/sim.zig#simulate

and the tests over 200 seeds:

<<< @/code/steps/42-many-seeds/src/sim.zig#tests

(`compile_pass`, `field_speeds_mps` and `field_climb_mps` become `pub` for it.) The game plays exactly as in the last
step; what changed is how sure you can be about it:

```sh
zig build test --summary all
```

```text
Build Summary: 3/3 steps succeeded; 126/126 tests passed
```

The game's files (`sim.zig` is new; `race.zig`, `course.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/42-many-seeds/src/main.zig [main.zig]
<<< @/code/steps/42-many-seeds/src/sim.zig [sim.zig]
<<< @/code/steps/42-many-seeds/src/race.zig [race.zig]
<<< @/code/steps/42-many-seeds/src/loop.zig [loop.zig]
<<< @/code/steps/42-many-seeds/src/keys.zig [keys.zig]
<<< @/code/steps/42-many-seeds/src/terminal.zig [terminal.zig]
<<< @/code/steps/42-many-seeds/src/screen.zig [screen.zig]
<<< @/code/steps/42-many-seeds/src/road.zig [road.zig]
<<< @/code/steps/42-many-seeds/src/course.zig [course.zig]
<<< @/code/steps/42-many-seeds/src/field.zig [field.zig]
<<< @/code/steps/42-many-seeds/src/text.zig [text.zig]
<<< @/code/steps/42-many-seeds/src/input.zig [input.zig]
<<< @/code/steps/42-many-seeds/src/map.zig [map.zig]
<<< @/code/steps/42-many-seeds/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/42-many-seeds.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/chance-and-computer-riders/42-testing-a-random-game) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
