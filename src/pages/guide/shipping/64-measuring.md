---
title: "Measuring"
description: "What each build mode trades, measuring a program so the number means something (warm-up, runs, the median, the optimiser deleting your work), and reading a profiler's output to find where the time goes."
group: "Shipping"
order: 1
step: 64-measuring
---

# Measuring

The game is finished. It plays, it saves, it races computer riders, and browsers watch it live. This last part gets
it ready for other people: fast where that matters, and packed up for every system. Both start the same way, with a
number. "It feels slow" can't be checked; "a race takes 150 µs" can, before and after a change.

<img class="lesson-art" src="/art/agama-ship.svg" alt="Agama, the course's lizard, with a stopwatch, packing the game into boxes for three systems" width="400" height="300" />

## Four build modes

Zig builds a program in one of four modes, chosen with `-Doptimize`:

| Mode | Optimised | Safety checks | Debug info | Made for |
|---|---|---|---|---|
| `Debug` (the default) | no | yes | yes | writing it: fast to compile, every mistake caught |
| `ReleaseSafe` | yes | yes | yes | shipping, when a crash is better than a wrong answer |
| `ReleaseFast` | yes | no | yes | shipping, when speed matters more |
| `ReleaseSmall` | for size | no | no | small downloads, small devices |

**Safety checks** are what turned a mistake into a clear panic all through this course: an index past the end, an
integer that overflows, `unreachable` reached. `ReleaseFast` and `ReleaseSmall` take them out. A mistake then
isn't caught: the program carries on with a wrong value, or crashes somewhere else, later. That's what "undefined
behaviour" means.

What does each cost here? The benchmark below simulates races, and on this machine (a 6-core Ryzen 5 5600G) said:

| Mode | One race | Compared with Debug |
|---|---|---|
| Debug | 2545.6 µs | 1× |
| ReleaseSafe | 148.7 µs | 17× faster |
| ReleaseFast | 90.0 µs | 28× faster |
| ReleaseSmall | 289.5 µs | 9× faster |

Never judge speed in Debug: it does no optimisation, on purpose, so it compiles quickly. The game's `tour` program
was 41 MB in Debug and 11 MB in ReleaseSafe; ReleaseSmall, which also drops debug info, made it 1.1 MB. Most of a
release build's size is debug info, which [Shipping it](/guide/shipping/67-shipping-it) deals with.

## A benchmark you can believe

A benchmark is a program that does the work you care about and times it. Three things make the time mean something:

- **Warm up first.** The first runs pay for things that won't happen again: the program's pages loading, caches
  filling, the CPU raising its clock speed. Run the work a couple of times before timing it.
- **Run it several times, and take the median.** Something else on the machine wakes up, and one run is slow. The
  median (the middle run) ignores one slow run; the mean (the average) doesn't.
- **Make sure the work happens.** This one needs explaining.

### The optimiser deletes work you don't use

The first version of the benchmark timed `work(0)`, 500 races from seed 0, and threw the answer away. In
ReleaseFast it said:

```text
fast: 9 runs of 500 races
  per race: fastest 0.0 us, median 0.0 us
```

The races hadn't got 90 µs faster. The optimiser had looked at `work(0)`: the same function, called with the same
number, returning the same answer every time, with nothing else changed by it. So it worked the answer out once,
before the timed loop, and the loop timed nothing. That's a correct optimisation, and the wrong benchmark.

Two fixes, both in the benchmark: the answer goes to `std.mem.doNotOptimizeAway`, which makes the compiler treat it
as used, and the seed is read through a `volatile` pointer, which tells the compiler the value could be different
each time it's read, so it can't reuse an earlier answer:

<<< @/code/steps/64-measuring/src/bench.zig#work

<<< @/code/steps/64-measuring/src/bench.zig#measure

`std.Io.Timestamp.now(io, .awake)` reads a clock that only goes forwards (unlike the time of day, which can jump
when the computer sets its clock). With the fixes, ReleaseFast gave 90.0 µs a race. When a benchmark says
something got much faster, first check whether the work still happens.

## A profiler: where the time goes

The benchmark says how long. A **profiler** says where. A sampling profiler stops the program thousands of times a
second, notes which function it was in, and counts. On Linux that's `perf`:

```sh
zig build -Doptimize=ReleaseSafe
perf record -o perf.data ./zig-out/bin/stats 20000
perf report -i perf.data --stdio
```

```text
    68.40%  stats    stats                 [.] main
    31.27%  stats    stats                 [.] Random.init__func_694.gen.fill
```

Nearly a third of the time is in one function from the standard library: `fill`, the random number generator
writing random bytes. And everything else is "main"? The optimiser **inlines** small functions, copying their code
into the caller, so `simulate`, `step` and `choosePlan` all became part of `main`. (In ReleaseFast, even `fill`
is inlined: 99.42% `main`.) To see inside, ask for source lines instead of functions; the debug info knows which
line every instruction came from:

```sh
perf report -i perf.data --sort srcline --stdio
```

```text
    13.07%  course.zig:67
     9.11%  Xoshiro256.zig:76
     5.28%  race.zig:231
     3.51%  Xoshiro256.zig:77
     3.49%  race.zig:292
     3.10%  sort.zig:687
```

Now it reads like a story. `course.zig:67` is `return segment.start_m <= position_m;`, the comparison inside the
binary search that finds which segment a rider is on. `Xoshiro256.zig:76` and `:77` are the random number
generator copying its bytes out one at a time. `race.zig:292` is the line that calls `terrainAt` for a computer
rider's plan. That's two suspects: the terrain lookup and the random numbers. The [next page](/guide/shipping/65-making-it-faster) deals with both.

Profile the mode you'll ship. A Debug profile finds Debug's problems (everything is slow there), not the program's.

::: info Profilers on each system
`perf` is Linux's. Ubuntu stops users recording by default; `sudo sysctl kernel.perf_event_paranoid=1` allows it
until the next reboot. On macOS, Instruments (part of Xcode) has a Time Profiler; on Windows, the Windows Performance
Analyzer or Intel's VTune. They all sample the same way and need the same debug info, so ReleaseSafe (or ReleaseFast)
with debug info kept is what to profile.
:::

::: tip Try it
Run `zig build bench` with each `-Doptimize` mode and compare. Then delete the `volatile` and run ReleaseFast again.
:::

## In the game

`src/bench.zig` is new, a fifth program: the rules and a clock. Its median:

<<< @/code/steps/64-measuring/src/bench.zig#median

and in `build.zig`, `zig build bench` runs it, in whatever mode `-Doptimize` says.

The game's files (`bench.zig` is new; `build.zig` changed):

::: code-group
<<< @/code/steps/64-measuring/src/bench.zig [bench.zig]
<<< @/code/steps/64-measuring/build.zig [build.zig]
<<< @/code/steps/64-measuring/src/board/events.zig [board/events.zig]
<<< @/code/steps/64-measuring/src/board/http.zig [board/http.zig]
<<< @/code/steps/64-measuring/src/board/main.zig [board/main.zig]
<<< @/code/steps/64-measuring/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/64-measuring/src/board/races.zig [board/races.zig]
<<< @/code/steps/64-measuring/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/64-measuring/src/board/sio/hub.zig [board/sio/hub.zig]
<<< @/code/steps/64-measuring/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/64-measuring/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/64-measuring/src/board/web.zig [board/web.zig]
<<< @/code/steps/64-measuring/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/64-measuring/src/c/c.h [c/c.h]
<<< @/code/steps/64-measuring/src/c/pace.c [c/pace.c]
<<< @/code/steps/64-measuring/src/c/pace.h [c/pace.h]
<<< @/code/steps/64-measuring/src/input.zig [input.zig]
<<< @/code/steps/64-measuring/src/keys.zig [keys.zig]
<<< @/code/steps/64-measuring/src/loop.zig [loop.zig]
<<< @/code/steps/64-measuring/src/main.zig [main.zig]
<<< @/code/steps/64-measuring/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/64-measuring/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/64-measuring/src/road.zig [road.zig]
<<< @/code/steps/64-measuring/src/screen.zig [screen.zig]
<<< @/code/steps/64-measuring/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/64-measuring/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/64-measuring/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/64-measuring/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/64-measuring/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/64-measuring/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/64-measuring/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/64-measuring/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/64-measuring/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/64-measuring/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/64-measuring/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/64-measuring/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/64-measuring/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/64-measuring/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/64-measuring/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/64-measuring/src/stats.zig [stats.zig]
<<< @/code/steps/64-measuring/src/terminal.zig [terminal.zig]
<<< @/code/steps/64-measuring/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/64-measuring.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shipping/64-measuring) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
