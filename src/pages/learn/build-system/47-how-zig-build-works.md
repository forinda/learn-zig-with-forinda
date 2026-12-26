---
title: "How zig build works"
description: "Check your understanding of the build graph, steps and artifacts, the cache, optimize modes and -D options."
group: "The build system"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 47-build-options
competency: "I can describe a project in build.zig with several programs and modules"
---

# How zig build works

**Read first:** [How zig build works](/guide/build-system/47-how-zig-build-works) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz What does the build function in build.zig do?
- [ ] Compiles the program, step by step
- [x] Describes a graph of steps; zig build then runs the ones the step you asked for depends on
- [ ] Runs every step it declares, in order
- [ ] Only lists the files to compile

`zig build run` runs `run` and what it needs (compiling), nothing else.
:::

::: quiz Which optimize mode keeps the safety checks (overflow, bounds, unwrapping null)?
- [ ] ReleaseFast
- [ ] ReleaseSmall
- [x] ReleaseSafe (and Debug)
- [ ] All of them

`ReleaseSafe` is fast and still stops with a message on those bugs: the usual choice for shipping.
:::

::: quiz zig build test --summary all reports fewer tests than you have. Why might that be?
- [ ] Some tests failed silently
- [x] Test programs whose inputs didn't change came from the cache and weren't run again
- [ ] The summary only counts tests in main.zig
- [ ] Tests in Debug mode are skipped

Nothing they test changed, so their last result stands. Delete `.zig-cache` to run everything.
:::

## Predict

```zig
// build.zig
const laps = b.option(u32, "laps", "How many laps") orelse 3;
options.addOption(u32, "laps", laps);
// src/main.zig
std.debug.print("{d}\n", .{@import("build_options").laps});
```

::: quiz What do zig build run and then zig build run -Dlaps=5 print?
- [ ] 0, then 5
- [x] 3, then 5
- [ ] null, then 5
- [ ] An error, then 5: -Dlaps is required

Without `-Dlaps`, `b.option` returns `null`, and `orelse 3` picks the default.
:::

## Fix it

```zig
const options = b.addOptions();
options.addOption(?u64, "seed", seed);
const mod = b.createModule(.{ .root_source_file = b.path("src/main.zig"), .target = target, .optimize = optimize });
const exe = b.addExecutable(.{ .name = "tour", .root_module = mod });
```

```text
src/main.zig:4:31: error: no module named 'build_options' available within module 'root'
```

::: quiz What's missing?
- [ ] A -Dseed on the command line
- [ ] options.addOption must come after addExecutable
- [x] mod.addOptions("build_options", options): the options module is made but never given to the game's module
- [ ] main.zig should @import("options")

An options module is a module like any other: the code can only import it once `build.zig` adds it, by name.
:::

## Build it

### Exercise

A `-Dlog=true` option (a `bool`, `false` by default): when it's set, the game prints every event of a race
(attacks, punctures) as it happens, as a line starting `log:`. With `if (build_options.log)`, a build without it
contains no logging code at all. Check both builds by hand, and keep `zig build test` passing in each
(`zig build test -Dlog=true`).

```sh
zig build test --summary all
```
