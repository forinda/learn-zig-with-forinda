---
title: "One file per job"
description: "Check your understanding of files, @import, pub, where things go and how every file's tests run."
group: "A terminal game"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 33-files
competency: "I can split a program into files and pass pointers between them"
---

# One file per job

**Read first:** [One file per job](/guide/terminal-game/33-one-file-per-job) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz Which of a file's declarations can another file use?
- [ ] All of them
- [x] Only the ones marked pub (and a pub struct's fields)
- [ ] Only functions
- [ ] Only the ones listed in build.zig

`pub` is the file's front door; everything else is private to it. Methods called from another file need `pub` too.
:::

::: quiz You add a new file, screen.zig, with tests, and import it from road.zig only. Do its tests run with zig build test?
- [ ] No: a file's tests only run if main.zig's test block names it
- [x] Yes, if road.zig is reached from the test root: every file the build reaches has its tests compiled
- [ ] Yes, always: zig build test runs every file in src/
- [ ] Only if build.zig lists it

The test build compiles the test root and everything it reaches. Naming every file in `main.zig`'s `test` block
makes sure each is reached even when nothing else imports it yet.
:::

## Predict

```zig
// root.zig
test "root" {}
test {
    _ = @import("b.zig"); // b.zig has one test of its own
}
```

```sh
zig test root.zig
```

::: quiz What's the last line?
- [ ] All 1 tests passed.
- [ ] All 2 tests passed.
- [x] All 3 tests passed.
- [ ] error: b.zig is not part of the build

The named test, the nameless block (it's a test too), and the test in `b.zig`, which the block brought in.
:::

## Fix it

::: code-group
```zig [a.zig]
const std = @import("std");
const b = @import("b.zig");
pub const name = "Compile Pass";
pub fn main() void {
    std.debug.print("{d} {d}\n", .{ b.lengthOf(), b.hidden() });
}
```
```zig [b.zig]
const a = @import("a.zig");
pub fn lengthOf() usize {
    return a.name.len;
}
fn hidden() u32 {
    return 7;
}
```
:::

```text
a.zig:5:52: error: 'hidden' is not marked 'pub'
b.zig:5:1: note: declared here
```

::: quiz What's the fix?
- [x] pub fn hidden() u32 in b.zig
- [ ] @import("b.zig").hidden with pub on the import
- [ ] Move main into b.zig
- [ ] export fn hidden() u32

A declaration another file uses must be `pub` where it's declared. `export` is for code called from outside Zig
(C, Part 11), not for other Zig files.
:::

## Build it

### Exercise

Give the courses a file of their own: move `CoursePlan`, `courses`, `CoursePick` and `closestCourse` from `main.zig`
into `courses.zig`, with a `//!` line saying what it's for. Mark `pub` only what `main.zig` needs, and add the file to
`main.zig`'s `test` block. Check the test count is the same before and after (`zig build test --summary all`), and
that `courses.zig` imports nothing from `main.zig`.

```sh
zig build test --summary all
```
