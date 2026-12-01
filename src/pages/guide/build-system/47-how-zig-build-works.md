---
title: "How zig build works"
description: "build.zig as a program that describes a graph of steps: artifacts, run, test and install, optimize modes, your own -D options, a check step, and the cache."
group: "The build system"
order: 1
step: 47-build-options
---

# How zig build works

Since Part 1 the game has been built by the same few lines of `build.zig`, copied from step to step without much
said about them. They were enough for one program. This part gives the project more: a second program, files built
into the game, a package, builds for other systems. All of that is said in `build.zig`, so first, what it is.

<img class="lesson-art" src="/art/agama-build.svg" alt="Agama, the course's lizard, with a spanner beside a stack of build blocks" width="400" height="300" />

## build.zig is a program

`build.zig` is Zig code. `zig build` compiles it and runs its `build` function, and that function doesn't build
anything itself. It **describes** what could be built: a graph of **steps**, each saying what it needs first.

```zig
pub fn build(b: *std.Build) void {
    const mod = b.createModule(.{ .root_source_file = b.path("src/main.zig"), .target = target, .optimize = optimize });
    const exe = b.addExecutable(.{ .name = "tour", .root_module = mod });  // a step: compile
    b.installArtifact(exe);                                               // install depends on compile
    const run = b.addRunArtifact(exe);                                    // a step: run it
    b.step("run", "Run the game").dependOn(&run.step);                    // a named step you can ask for
}
```

Then `zig build run` asks for the step called `run`. Zig works out what it depends on (running needs the compiled
program, compiling needs the source) and does exactly that, no more. `--summary all` shows the graph it walked:

```text
install success
+- install tour cached
   +- compile exe tour debug native cached 11ms MaxRSS:38M
      +- options cached
```

`zig build -l` lists the steps you can ask for:

```text
  install (default)            Copy build artifacts to prefix path
  uninstall                    Remove build artifacts from prefix path
  run                          Run the game
  test                         Run the tests
  check                        Check that everything compiles
```

The words worth knowing:

| Word | Means |
|---|---|
| **module** | Zig source with a root file, a target and an optimize mode: what gets compiled |
| **artifact** | something compiled from a module: an executable, a library, a test program |
| **step** | one thing to do (compile, run, install, write a file), with the steps it depends on |
| **install** | copy artifacts into `zig-out/` (`zig-out/bin/tour`); the default when you type plain `zig build` |
| **LazyPath** | a path that may not exist yet: a file in the project, or one a step will produce |

## The cache

Every step's result is kept in `.zig-cache/`, labelled by everything that went into it: the source files, the
options, the compiler version. Ask for it again with nothing changed, and Zig reuses it: that's the `cached` in the
summary. Change one file and only the steps that depended on it run again.

That's why a second `zig build test` is instant, and why `zig build test --summary all` sometimes reports fewer
tests than you have: the cached ones weren't run, because nothing they test changed. Delete `.zig-cache/` to start
from nothing; it's safe, only slow.

## Optimize modes

`-Doptimize=...` is the first option every `build.zig` has (`b.standardOptimizeOption`). The game, built four ways:

| Mode | Safety checks | Speed | Size of `tour` | For |
|---|---|---|---|---|
| `Debug` (default) | yes | slow | 18.4 MB | writing it |
| `ReleaseSafe` | yes | fast | 5.3 MB | shipping, usually |
| `ReleaseFast` | **no** | fastest | 5.7 MB | when you've measured that checks cost too much |
| `ReleaseSmall` | **no** | fast | 0.3 MB | when size matters most |

The checks are the ones that have caught you all course: integer overflow, an index out of bounds, `.?` on null,
`unreachable`. In the fast modes they're gone, and a bug that would have stopped with a clear message instead does
something undefined. `ReleaseSafe` is the sensible default for a program you hand to people.

The other standard option, `-Dtarget`, is in [Dependencies and cross-compiling](/guide/build-system/50-dependencies-and-cross-compiling).

## Options of your own

`b.option` declares a `-D` option of any simple type. Its value is known in `build.zig`; to get it into the
program, put it in an **options module**, which the code imports like any other:

```zig
const seed = b.option(u64, "seed", "Race every season with this seed (default: a fresh one each time)");
const options = b.addOptions();
options.addOption(?u64, "seed", seed);
mod.addOptions("build_options", options);  // the code: @import("build_options").seed
```

```sh
zig build run -Dseed=42
```

Not given, `b.option` returns `null`; that's why the option is a `?u64`. A wrong value, or an option that doesn't
exist, stops the build with a list of the options there are:

```text
error: expected -Dseed to be an integer of type u64
error: invalid option: "sed"
```

In the code, `build_options.seed` is a constant, known while compiling. With no `-Dseed` it's `null`, and an
`if (build_options.seed) |s|` around the seed question means a build with a seed doesn't even contain the code that
asks.

Options are for things decided when building: a seed for a demo, extra logging, a feature left out. Things the
player decides each run are arguments (`zig build run -- --help`) or questions.

## A step of your own

`b.step` makes a named step; `dependOn` says what it does. A `check` step that compiles everything and runs
nothing:

```zig
const check = b.step("check", "Check that everything compiles");
check.dependOn(&exe.step);    // compile the game
check.dependOn(&tests.step);  // compile the tests (without running them)
```

It's faster than `zig build test` and installs nothing, which is what an editor wants when it checks your code as you
type (the Zig language server, ZLS, can run it on every save).

::: tip Try it
Run `zig build run -Dseed=7` twice and compare the races. Then run `zig build -Doptimize=ReleaseFast` and
`ls -l zig-out/bin`, and try the same with `ReleaseSmall`.
:::

## In the game

The game's `build.zig`, with the option and the step:

<<< @/code/steps/47-build-options/build.zig#options

<<< @/code/steps/47-build-options/build.zig#steps

and in `main.zig`, the seed question only when there's no seed built in:

<<< @/code/steps/47-build-options/src/main.zig#build-seed

```text
Which course first? (Compile Pass, Linker Loop, Route Planner) seed 42
```

The game's files (`build.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/47-build-options/build.zig [build.zig]
<<< @/code/steps/47-build-options/src/main.zig [main.zig]
<<< @/code/steps/47-build-options/src/course_format.zig [course_format.zig]
<<< @/code/steps/47-build-options/src/course_files.zig [course_files.zig]
<<< @/code/steps/47-build-options/src/best.zig [best.zig]
<<< @/code/steps/47-build-options/src/save.zig [save.zig]
<<< @/code/steps/47-build-options/src/course.zig [course.zig]
<<< @/code/steps/47-build-options/src/season.zig [season.zig]
<<< @/code/steps/47-build-options/src/sim.zig [sim.zig]
<<< @/code/steps/47-build-options/src/race.zig [race.zig]
<<< @/code/steps/47-build-options/src/loop.zig [loop.zig]
<<< @/code/steps/47-build-options/src/keys.zig [keys.zig]
<<< @/code/steps/47-build-options/src/terminal.zig [terminal.zig]
<<< @/code/steps/47-build-options/src/screen.zig [screen.zig]
<<< @/code/steps/47-build-options/src/road.zig [road.zig]
<<< @/code/steps/47-build-options/src/field.zig [field.zig]
<<< @/code/steps/47-build-options/src/text.zig [text.zig]
<<< @/code/steps/47-build-options/src/input.zig [input.zig]
<<< @/code/steps/47-build-options/src/map.zig [map.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/47-build-options.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/build-system/47-how-zig-build-works) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
