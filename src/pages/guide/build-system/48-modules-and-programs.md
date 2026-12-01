---
title: "Modules and programs"
description: "Modules as units of code imported by name, splitting the rules from the terminal, several programs in one project sharing a module, and each module's tests."
group: "The build system"
order: 2
step: 48-modules
---

# Modules and programs

Since [Part 6](/guide/terminal-game/33-one-file-per-job) the game is in files, and files import each other by path:
`@import("race.zig")`. That's fine inside one program. Now the project wants a second program, a tool that
simulates hundreds of races and counts who wins, and it needs the rules (courses, riders, `simulate`) without the
terminal, the keyboard and the screen. Importing `../race.zig` from another program's folder would work, until it
doesn't. Zig's answer is the **module**.

## A module is a unit you import by name

You've used modules all along: `std` is one. `@import("std")` doesn't name a file, it names a module, and the
compiler knows where that module's root file is. Your own code can be modules too, declared in `build.zig`:

```zig
const sim = b.createModule(.{ .root_source_file = b.path("src/sim/root.zig"), .target = target, .optimize = optimize });
const game = b.createModule(.{
    .root_source_file = b.path("src/main.zig"),
    .target = target,
    .optimize = optimize,
    .imports = &.{.{ .name = "sim", .module = sim }},  // the game may import "sim"
});
```

Now any file of the game can write `@import("sim")` and get what `src/sim/root.zig` makes `pub`. A module is:

- **a root file**, and every file it imports by path;
- **its own target and optimize mode**;
- **a list of modules it may import by name**: `std` always, and whatever `build.zig` adds.

## What goes where

The split follows one question: does this file need the terminal? The rules don't. A race is numbers changing over
time; printing it is somebody else's job.

| `sim` (src/sim/) | the game (src/) |
|---|---|
| courses, riders, races, seasons, the map | `main.zig`: the questions, the season loop |
| `simulate`, the course format, save files | the screen, the terminal, the keyboard, drawing the road |
| `text.zig`: feeds, edit distance | `input.zig`: reading answers |

`src/sim/root.zig` is the module's front door. It decides what the outside sees:

```zig
pub const course = @import("course.zig");
pub const race = @import("race.zig");
pub const sim = @import("sim.zig");
// ...one line per file
```

so the game writes `@import("sim").race.Race`. Inside the module, files still import each other by path, as before.

That boundary is checked. Files belong to exactly one module, and a game file that sneaks in by path is an error:

```text
src/sim/race.zig:1:1: error: file exists in modules 'sim' and 'root'
src/sim/race.zig:1:1: note: files must belong to only one module
```

And a module that wasn't given `sim` can't import it at all:

```text
src/stats.zig:5:26: error: no module named 'sim' available within module 'root'
```

This is the real gain. It's written down, in one place, what depends on what, and the compiler enforces it: the rules
can't reach into the game's screen or keyboard code by accident, because `sim` was never given the game.

## Two programs, one project

With the rules in a module, a second program is a few lines of `build.zig`: another root file, importing the same
`sim`:

```zig
const stats_mod = b.createModule(.{
    .root_source_file = b.path("src/stats.zig"),
    .target = target,
    .optimize = optimize,
    .imports = &.{.{ .name = "sim", .module = sim }},
});
const stats = b.addExecutable(.{ .name = "stats", .root_module = stats_mod });
b.installArtifact(stats);
```

`zig build` now installs `zig-out/bin/tour` and `zig-out/bin/stats`. A `stats` step runs it with arguments:

```sh
zig build stats -- 500
```

```text
500 races, 266 punctures
  A    76
  B    75
  C    34
  D    76
  E    22
  F    50
  G    45
  H   122
```

The same module is compiled once and used by both: `sim` doesn't know or care which program it's in.

## Tests per module

A test program is built from one module, and runs the tests that module reaches. With three modules, `zig build test`
runs three test programs:

```zig
const test_step = b.step("test", "Run the tests");
for ([_]*std.Build.Module{ sim, game, stats_mod }) |mod| {
    const tests = b.addTest(.{ .root_module = mod });
    test_step.dependOn(&b.addRunArtifact(tests).step);
}
```

```text
Build Summary: 8/8 steps succeeded; 150/150 tests passed
+- run test 108 pass (108 total) 2s MaxRSS:6M
+- run test 40 pass (40 total) 22ms MaxRSS:5M
+- run test 2 pass (2 total) 468ms MaxRSS:4M
```

Inside a module, a test block still has to *reach* a file for its tests to run: that's the
`test { _ = course; _ = race; ... }` in `src/sim/root.zig`.

## When to make a module

A module is worth it when code is **shared** (two programs, or a library others use) or when a **boundary** is worth
enforcing (the rules never touch the terminal). Not for every folder: a few files that only one program uses are fine
importing each other by path. The next step in this direction, a module that's its own package with its own
`build.zig`, is the [last page](/guide/build-system/50-dependencies-and-cross-compiling)'s.

::: tip Try it
Add `@import("../terminal.zig")` to a file in `src/sim/` and build. Then think about where a "print the results
table" function belongs, and why.
:::

## In the game

`build.zig` declares the modules and the two programs:

<<< @/code/steps/48-modules/build.zig#modules

<<< @/code/steps/48-modules/build.zig#programs

The rules moved to `src/sim/`, behind `root.zig`:

<<< @/code/steps/48-modules/src/sim/root.zig

and `stats.zig` is the new program:

<<< @/code/steps/48-modules/src/stats.zig#count

The game plays exactly as before.

The game's files (`src/sim/` and `stats.zig` are new places and files; the game's files import `sim` by name):

::: code-group
<<< @/code/steps/48-modules/build.zig [build.zig]
<<< @/code/steps/48-modules/src/main.zig [main.zig]
<<< @/code/steps/48-modules/src/stats.zig [stats.zig]
<<< @/code/steps/48-modules/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/48-modules/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/48-modules/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/48-modules/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/48-modules/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/48-modules/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/48-modules/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/48-modules/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/48-modules/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/48-modules/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/48-modules/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/48-modules/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/48-modules/src/loop.zig [loop.zig]
<<< @/code/steps/48-modules/src/keys.zig [keys.zig]
<<< @/code/steps/48-modules/src/terminal.zig [terminal.zig]
<<< @/code/steps/48-modules/src/screen.zig [screen.zig]
<<< @/code/steps/48-modules/src/road.zig [road.zig]
<<< @/code/steps/48-modules/src/input.zig [input.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/48-modules.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/build-system/48-modules-and-programs) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
