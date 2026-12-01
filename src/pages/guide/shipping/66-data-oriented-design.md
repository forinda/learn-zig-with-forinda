---
title: "Data-oriented design"
description: "What the CPU actually fetches from memory, storing data by rider or by field (MultiArrayList), measuring when the layout matters and when it doesn't, and vectors (SIMD) as a side section."
group: "Shipping"
order: 3
step: 66-data-oriented
---

# Data-oriented design

The last two pages made the program do less. This one is about where the data sits in memory, and how that changes
the speed of the same work. **Data-oriented design** means choosing a layout for the way the data is used, rather
than for how it's described. The result here is honest: for the game's eight riders it doesn't matter. The page
shows that with numbers, and finds the size of field where it starts to matter a lot.

## What the CPU fetches

Memory is slow next to the CPU. Reading a number from main memory takes around a hundred times longer than adding two
numbers. So the CPU keeps copies of recently used memory in **caches**: small, fast memories close to it. This
machine has 32 KB per core (L1), 512 KB per core (L2), and 16 MB shared (L3).

Two things about caches decide how fast a loop over a lot of data runs:

- Memory is fetched in **cache lines** of 64 bytes, never a single number. Ask for one `f64` and the 56 bytes next
  to it come too.
- Reading memory in order is fast: the CPU notices and fetches the next lines before they're asked for.

So the question for any loop over many things is: of the bytes each cache line brings in, how many does the loop use?

## By rider, or by field

The game stores its riders the way they're described: one `Rider` struct each, every rider's fields together, in a
slice. That's called an **array of structs**:

```zig
const by_rider: []Rider = ...; // position, speed, energy, plan, name... then the next rider
```

A `Rider` is 80 bytes. "Who's in front?" (`leaderOf`) reads only `position_m`, 8 bytes of each 80. Every cache
line it brings in is mostly speeds and energies it doesn't look at.

The other way is to store each field in its own array: all the positions together, all the speeds together. That's
a **struct of arrays**, and Zig's standard library has it ready-made, as `std.MultiArrayList`:

<<< @/code/steps/66-data-oriented/src/layout.zig#soa

It takes the same `Rider` type and stores it by field. `append` and `get` still work a rider at a time, and
`items(.position_m)` is a plain `[]f64` of every position, so "who's in front?" reads nothing else: eight
positions per cache line, every byte used.

## Measured: when it matters

`zig build layout -Doptimize=ReleaseFast` asks "who's in front?" over fields of a thousand to a million riders,
stored both ways (and a third way, below), and times one answer:

<<< @/code/steps/66-data-oriented/src/layout.zig#measure

```text
a rider is 80 bytes; a position is 8
   riders         MB      by rider      by field       vectors
     1000        0.1        503 ns        351 ns        200 ns
    10000        0.8       6022 ns       3453 ns       2037 ns
   100000        8.0      62681 ns      34788 ns      23116 ns
  1000000       80.0    3676888 ns     401627 ns     242194 ns
```

Up to 100 000 riders (8 MB, inside the 16 MB L3 cache) storing by field is 1.4 to 1.8 times faster. At a million
riders the field is 80 MB, far bigger than any cache, and every line comes from main memory. Then storing by rider
is **9 times** slower: it brings ten times as many bytes from memory for the same answer.

The game has 8 riders: 640 bytes, ten cache lines, always in L1. Changing `Race` to a `MultiArrayList` would mean
rewriting every function that takes a `Rider`, for a gain this table says is a few nanoseconds a step. So the game
stays as it is. A crowd of a million (a mass-participation ride, particles in a game, rows in a database) is where
storing by field pays, and the layout is worth deciding at the start, because changing it later touches everything.

Which fields a loop reads is the thing to look at. A loop that reads every field of every rider (`Race.step`
does: speed, energy, plan, position) gains little from the split. A loop that reads one field of many is where it
pays.

## Vectors (SIMD)

The third column uses **vectors**. A modern CPU can do the same operation on several numbers in one instruction:
compare four `f64`s with four others at once. That's **SIMD** (single instruction, multiple data), and Zig writes it
with the `@Vector` type:

<<< @/code/steps/66-data-oriented/src/layout.zig#simd

`@Vector(n, f64)` is `n` floats that arithmetic works on all together: `@max(best, v)` keeps the larger of each
pair. `@reduce(.Max, best)` then finds the largest of the vector. `std.simd.suggestVectorLength` asks how many fit
the target CPU's registers. Vectors only work on data that's next to each other in memory: positions stored by
field. With riders stored by rider there's nothing to load a vector from. The two ideas go together.

Vectors gave another 1.5 to 1.75 times over storing by field. The compiler often vectorises simple loops by itself in
ReleaseFast; writing `@Vector` makes sure, and works for loops it wouldn't vectorise. A test checks that all three
ways agree on who's in front, including ties (the first rider at the front position leads, as in `leaderOf`).

::: tip Try it
Run `zig build layout` without `-Doptimize`. In Debug, do the three columns still differ the same way?
:::

## In the game

`src/layout.zig` is a sixth program, and `build.zig` has a `layout` step that runs it. The game's own race is
unchanged: the measurement said so.

The game's files (`layout.zig` is new; `build.zig` changed):

::: code-group
<<< @/code/steps/66-data-oriented/src/layout.zig [layout.zig]
<<< @/code/steps/66-data-oriented/build.zig [build.zig]
<<< @/code/steps/66-data-oriented/src/bench.zig [bench.zig]
<<< @/code/steps/66-data-oriented/src/board/events.zig [board/events.zig]
<<< @/code/steps/66-data-oriented/src/board/http.zig [board/http.zig]
<<< @/code/steps/66-data-oriented/src/board/main.zig [board/main.zig]
<<< @/code/steps/66-data-oriented/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/66-data-oriented/src/board/races.zig [board/races.zig]
<<< @/code/steps/66-data-oriented/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/66-data-oriented/src/board/sio/hub.zig [board/sio/hub.zig]
<<< @/code/steps/66-data-oriented/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/66-data-oriented/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/66-data-oriented/src/board/web.zig [board/web.zig]
<<< @/code/steps/66-data-oriented/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/66-data-oriented/src/c/c.h [c/c.h]
<<< @/code/steps/66-data-oriented/src/c/pace.c [c/pace.c]
<<< @/code/steps/66-data-oriented/src/c/pace.h [c/pace.h]
<<< @/code/steps/66-data-oriented/src/input.zig [input.zig]
<<< @/code/steps/66-data-oriented/src/keys.zig [keys.zig]
<<< @/code/steps/66-data-oriented/src/loop.zig [loop.zig]
<<< @/code/steps/66-data-oriented/src/main.zig [main.zig]
<<< @/code/steps/66-data-oriented/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/66-data-oriented/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/66-data-oriented/src/road.zig [road.zig]
<<< @/code/steps/66-data-oriented/src/screen.zig [screen.zig]
<<< @/code/steps/66-data-oriented/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/66-data-oriented/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/66-data-oriented/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/66-data-oriented/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/66-data-oriented/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/66-data-oriented/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/66-data-oriented/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/66-data-oriented/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/66-data-oriented/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/66-data-oriented/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/66-data-oriented/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/66-data-oriented/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/66-data-oriented/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/66-data-oriented/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/66-data-oriented/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/66-data-oriented/src/stats.zig [stats.zig]
<<< @/code/steps/66-data-oriented/src/terminal.zig [terminal.zig]
<<< @/code/steps/66-data-oriented/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/66-data-oriented.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shipping/66-data-oriented-design) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
