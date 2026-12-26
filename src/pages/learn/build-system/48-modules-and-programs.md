---
title: "Modules and programs"
description: "Check your understanding of modules imported by name, the boundary between them, several programs, and tests per module."
group: "The build system"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 48-modules
competency: "I can describe a project in build.zig with several programs and modules"
---

# Modules and programs

**Read first:** [Modules and programs](/guide/build-system/48-modules-and-programs) in the Guide. This lesson checks
you understood it.

## Recall

::: quiz What decides whether a file can write @import("sim")?
- [ ] Whether a folder called sim exists next to it
- [x] Whether build.zig gave that file's module an import named "sim"
- [ ] Whether sim/root.zig marks the file pub
- [ ] Nothing: any file can import any module

A module's imports are listed in `build.zig`; anything else is an error.
:::

::: quiz Why did the rules move into a module of their own?
- [ ] Modules compile faster than files
- [ ] Zig requires every folder to be a module
- [x] A second program (stats) needs the rules without the terminal, and the boundary (rules never touch the screen) is checked by the compiler
- [ ] So the tests run in parallel

Make a module when code is shared or when a boundary is worth enforcing, not for every folder.
:::

## Predict

A game file, `src/road.zig`, changed to import a rules file by path:

```zig
const Rider = @import("sim/race.zig").Rider;
```

::: quiz What happens when you build?
- [ ] It works: src/sim/race.zig is inside src/
- [ ] Two copies of race.zig are compiled, and it works
- [x] An error: the file exists in modules 'sim' and 'root', and a file belongs to only one module
- [ ] A warning, then it works

`@import("sim").race.Rider` is the only way in from outside the module.
:::

## Fix it

`src/sim/root.zig` without its last lines:

```zig
pub const course = @import("course.zig");
pub const race = @import("race.zig");
// ...one line per file
```

```text
Build Summary: 8/8 steps succeeded; 42/42 tests passed
+- run test success 11ms MaxRSS:4M
+- run test 40 pass (40 total) 23ms MaxRSS:5M
+- run test 2 pass (2 total) 395ms MaxRSS:4M
```

::: quiz Everything passes. What's wrong?
- [ ] Nothing: 42 tests passed
- [x] The rules' 108 tests no longer run: without a test block that reaches the files (test { _ = course; ... }), the sim test program has none
- [ ] The stats tests ran twice
- [ ] The game's tests replaced the rules'

`pub const` alone doesn't pull a file's tests in. A green build with far fewer tests is the clue.
:::

## Build it

### Exercise

A third program, `replay`: `zig build replay -- 42` simulates seed 42 and prints the winner, the time and the
punctures, using `sim` only. Give it its own root file, module and run step, and add its module to the test step.
Tests first, in `replay.zig`: the same seed twice gives the same lines.

```sh
zig build test --summary all
```
