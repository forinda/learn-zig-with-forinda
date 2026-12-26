---
title: "In the race"
description: "Check your understanding of embedding a language: a load-once API, converting types by name, and proving scripts match native code."
group: "An interpreter"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-in-the-race
competency: "I can make an interpreter fast and safe to embed"
---

# In the race

**Read first:** [In the race](/projects/interpreter/05-in-the-race) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is the API two calls, load and decide?
- [ ] Zig functions can't do both
- [x] Everything that can fail (parse, check, compile) happens once before the race; decide runs thousands of times and can't fail
- [ ] decide needs an allocator
- [ ] load is slower on Windows

Separate the expensive, failing work from the cheap, safe work.
:::

::: quiz How do the game's Terrain and ride's Terrain convert?
- [ ] They're the same type
- [x] By name: @tagName gives the game's name, stringToEnum finds ride's
- [ ] By number: @intFromEnum
- [ ] With a big switch

ride doesn't depend on the game; a renamed terrain would fail in the tests.
:::

::: quiz What shows the scripted rules really are the game's?
- [ ] They look the same
- [x] Seed for seed, the same 200 races, and over 20 000 races the same wins and punctures
- [ ] They're both called default
- [ ] The script is shorter

Not similar results: identical ones.
:::

## Predict

Rider A rides `attacker.ride` (flat out unless under 5 energy) over 20 000 races, against seven riders on the game's
tactics. With the game's own tactics, A won 2792.

::: quiz About how many does A win now?
- [ ] About 2792: tactics don't matter
- [ ] More than 4000
- [x] About 1200: it empties itself early
- [ ] 0

1213 in the run on the page.
:::

## Fix it

`scripted` with the game's terrain passed straight through:

```zig
.terrain = terrain,
```

```text
src/sim/race.zig:251:10: error: expected type 'value.Terrain', found 'course.Terrain'
src/sim/course.zig:11:21: note: enum declared here
```

::: quiz Why, when both enums have the same names?
- [ ] One of them is missing a value
- [x] They're different types that happen to share names; Zig doesn't convert between them, so convert by name
- [ ] ride's Terrain is private
- [ ] Enums can't be passed to functions

Two enums with the same names are still two types.
:::

## Build it

### Exercise

A script per rider: `riders/A.ride` to `riders/H.ride`, each used for that rider if it exists (`stats --riders
riders/`). Riders without one use the game's tactics. Tests first: no files gives the same races as before.

```sh
zig build test --summary all
```

## Stretch

Functions, without recursion: `def name(args):` with a body, called as `name(...)`. Keep the guarantee that every
script ends: the checker refuses a function that calls itself, directly or through another (a cycle in the call
graph, which you can find with the topological sort from [Part 5](/guide/data-structures/32-topological-sort)).
