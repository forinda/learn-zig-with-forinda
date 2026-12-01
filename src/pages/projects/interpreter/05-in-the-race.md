---
title: "In the race"
description: "Embedding a language in a program: a small API (load once, decide often), checking scripts before the race starts, converting between the game's types and the script's, proving the scripted rules give the same races, and what real embedded languages add."
group: "An interpreter"
order: 5
step: 05-in-the-race
---

# In the race

`ride` runs scripts on the command line. Its purpose is to run them inside Tour, so this step takes the game from
[step 67](/guide/shipping/67-shipping-it) and gives it the interpreter, as a package. Putting a language inside a
program is called **embedding**: Lua inside games and Neovim, Python inside Blender, JavaScript inside browsers.

## A small API: load once, decide often

The interpreter from steps 01 to 04 is copied into `packages/ride`, and the game sees one file of it:

<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/ride.zig#api

Two calls. `load` does everything that can fail (parsing, checking, compiling), once, before the race. `decide`
runs the bytecode, thousands of times a race, and can't fail. An embedding API is easy to use safely when the
expensive, failing work and the cheap, safe work are separate calls.

The build adds it like the other packages:

<<< @/code/projects/ride/steps/05-in-the-race/build.zig#ride

## The game asks the script

A rider now has `tactics`: a script, or null for the game's own rules. Each second, a computer rider with a script
asks it:

<<< @/code/projects/ride/steps/05-in-the-race/src/sim/race.zig#scripted

The game and `ride` each have their own `Terrain` and `Plan`, with the same names, so each value converts **by
name**: `@tagName` gives the game's name, `stringToEnum` finds `ride`'s. `ride` doesn't depend on the game, and the
game's types stay its own. If either renamed a terrain, the `.?` would fail on the first race the tests run.

## The same races

The claim that matters: the game's own rules, as `riders/default.ride`, give **exactly** the same races. Not similar
results: the same winner, the same time and the same punctures, seed for seed:

<<< @/code/projects/ride/steps/05-in-the-race/src/sim/sim.zig#test-same

And on a bigger scale, `stats` over 20 000 races, rider A riding the script against seven riders on the game's code:

```text
$ zig build stats -Doptimize=ReleaseFast -- 20000
20000 races, 10131 punctures, 436 ms (rider A: the game's own tactics)
  A  2792  ####################
$ zig build stats -Doptimize=ReleaseFast -- 20000 --tactics riders/default.ride
20000 races, 10131 punctures, 753 ms (rider A: riders/default.ride)
  A  2792  ####################
```

The same 2792 wins, and the same 10 131 punctures. The races take about 1.7 times as long, because one rider in eight
asks the VM instead of running Zig.

## Does patience pay?

Now the point of a script language: changing how a rider races without changing the game.

<<< @/code/projects/ride/steps/05-in-the-race/riders/attacker.ride

<<< @/code/projects/ride/steps/05-in-the-race/riders/patient.ride

```text
20000 races, 10144 punctures, 534 ms (rider A: riders/attacker.ride)
  A  1213  ########
20000 races, 10142 punctures, 594 ms (rider A: riders/patient.ride)
  A  1923  #############
```

Flat out from the start, rider A wins less than half as often: it empties itself and recovers on the climbs. Patient
does better, but not as well as the game's own rules, which go uphill when keen and fresh. Rider A is the same rider
with the same legs every time; only its script changed. Write yours and see if you can beat 2792.

## Mistakes stop before the race

A script is loaded, checked and compiled before any race starts. A typo is a message, with where, and no race runs:

<<< @/code/projects/ride/steps/05-in-the-race/src/stats.zig#load

```text
$ zig build stats -- 100 --tactics riders/typo.ride
riders/typo.ride:2:12: error: recovr has no value here, did you mean recover?
        return recovr
               ^
```

## What real embedded languages add

| Feature | Why |
|---|---|
| loops and functions, with a **step limit** | more power, and the game still stops a script that runs too long |
| **sandboxing** | a script from a stranger can't open files or the network (`ride` has nothing to reach them with) |
| a **JIT** | scripts compiled to machine code: LuaJIT is often within a few times of C |
| debugging: breakpoints, stepping, stack traces | finding why a script did what it did |
| hot reload | change the script while the game runs |
| a standard library | text, maths, lists and maps, without writing them each time |

`ride` has the core all of them share: a lexer, a parser, a checker that makes errors early and clear, a tree-walker
to get it right, and a compiler and VM to make it fast, held to the native code by tests on every input.

::: tip Try it
Write a script that beats 2792 wins for rider A over 20 000 races. Hint: the game's rules attack on climbs only when
keen and above 50 energy; is 50 the best number?
:::

## In the project

This step is Tour (step 67) with `ride` added: `packages/ride` (the interpreter, plus `ride.zig`, its API), a
rider's `tactics` in `sim/race.zig`, `simulateWith` in `sim/sim.zig`, `--tactics` in `stats.zig`, and the
scripts in `riders/`. The files that changed or are new (the rest is step 67's, unchanged):

::: code-group
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/ride.zig [packages/ride/src/ride.zig]
<<< @/code/projects/ride/steps/05-in-the-race/src/sim/race.zig [src/sim/race.zig]
<<< @/code/projects/ride/steps/05-in-the-race/src/sim/sim.zig [src/sim/sim.zig]
<<< @/code/projects/ride/steps/05-in-the-race/src/stats.zig [src/stats.zig]
<<< @/code/projects/ride/steps/05-in-the-race/src/sim/root.zig [src/sim/root.zig]
<<< @/code/projects/ride/steps/05-in-the-race/build.zig [build.zig]
<<< @/code/projects/ride/steps/05-in-the-race/build.zig.zon [build.zig.zon]
<<< @/code/projects/ride/steps/05-in-the-race/riders/default.ride [riders/default.ride]
<<< @/code/projects/ride/steps/05-in-the-race/riders/attacker.ride [riders/attacker.ride]
<<< @/code/projects/ride/steps/05-in-the-race/riders/patient.ride [riders/patient.ride]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/build.zig [packages/ride/build.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/build.zig.zon [packages/ride/build.zig.zon]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/lexer.zig [packages/ride/src/lexer.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/parser.zig [packages/ride/src/parser.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/ast.zig [packages/ride/src/ast.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/check.zig [packages/ride/src/check.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/value.zig [packages/ride/src/value.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/eval.zig [packages/ride/src/eval.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/compile.zig [packages/ride/src/compile.zig]
<<< @/code/projects/ride/steps/05-in-the-race/packages/ride/src/vm.zig [packages/ride/src/vm.zig]

:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/interpreter/05-in-the-race) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
