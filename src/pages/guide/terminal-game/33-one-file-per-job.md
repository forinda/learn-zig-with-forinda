---
title: "One file per job"
description: "Splitting a program into files: @import of your own files, pub, //! doc comments, where things go, tests in every file and how they all run, and import cycles."
group: "A terminal game"
order: 1
step: 33-files
---

# One file per job

The game is one file of 2 200 lines. Finding the edit distance means scrolling past the race, the course parser
and the map; changing the race means scrolling past the trie. Every page of this course ends with the whole file,
and it's long enough now that nobody reads it. Before the game becomes a real-time game, it gets organised: one
file per job, each short enough to read in one sitting.

<img class="lesson-art" src="/art/agama-game.svg" alt="Agama, the course's lizard, at a keyboard with the arrow keys lit up, a race frame on the screen beside it" width="400" height="300" />

## A file is a struct

Every `.zig` file is a struct, and `@import` gives it to you:

```zig
const std = @import("std");          // the standard library: a file in Zig's own folder
const course = @import("course.zig"); // a file of yours, next to this one
```

What the file declares at its top level are the struct's members: `course.parseCourse`, `course.Course`. To use
just one thing, import it by name:

```zig
const Course = @import("course.zig").Course;
```

The game does that, one line per name at the top of each file, so the rest of the code reads exactly as it did
when it was all one file.

## pub: what other files may use

A declaration is private to its file unless it's marked `pub`:

```text
a.zig:5:52: error: 'hidden' is not marked 'pub'
b.zig:5:1: note: declared here
```

That's a feature: `pub` is the file's front door. Mark what other files need, and nothing else; the rest can change
without anyone else noticing. A struct's methods need `pub` too, when they're called from another file
(`race.step()` in `main.zig`); its fields are always visible.

## What goes where

Split by **job**, not by kind of thing (not "all the structs in one file, all the functions in another"). A good
file is one you could describe in a sentence, and the sentence goes at the top as a `//!` comment (a doc comment for
the file itself):

```zig
//! The race: riders, the race itself, its events and marks, the order, the splits and the results.
```

The game's files, and who uses whom:

```mermaid
flowchart TB
    main["main.zig"] --> input["input.zig"]
    main --> field["field.zig"]
    main --> map["map.zig"]
    input --> field
    field --> race["race.zig"]
    race --> course["course.zig"]
    map --> course
```

(`text.zig` and `season.zig` need nothing; `road.zig` needs `race.zig`; `main.zig` needs everything.) The arrows
only point one way: lower files never import higher ones. Nothing forces that, but it keeps each file usable, and
testable, on its own.

### Import cycles

Zig allows two files to import each other:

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
const a = @import("a.zig"); // a imports b, and b imports a
pub fn lengthOf() usize {
    return a.name.len;
}
pub fn hidden() u32 {
    return 7;
}
```
:::

```sh
zig run a.zig
```

```text
12 7
```

It compiles because Zig only looks at what's actually used. But a cycle means neither file makes sense without the
other: usually a sign one of them is doing two jobs, or something belongs in a third file.

## Tests in every file

Tests live next to the code they test, in each file. `zig build test` compiles the test root (`main.zig`, set in
`build.zig`) and every file *it reaches*. A file nobody imports in a test build never has its tests run, and nothing
tells you. So `main.zig` names every file once, in a nameless `test` block:

```zig
test {
    _ = @import("race.zig");
    _ = @import("course.zig");
    // ... every other file
}
```

`_ =` says "use this, for nothing": enough to bring the file, and its tests, into the build. Forget a file here and
its tests quietly stop running (the [lesson](/learn/terminal-game/33-one-file-per-job) has you check yours).

::: tip Try it
Comment out one line of that `test` block, run `zig build test --summary all`, and compare the count. Then put it
back.
:::

## Which split when

| You have | Do | Because |
|---|---|---|
| a file you can't describe in one sentence | split it by job | one job, one place to look |
| a few small functions that only one file uses | keep them in that file, not `pub` | nothing else depends on them |
| two files that import each other | move the shared part to a third | each file stands on its own |
| a type and the functions that work on it | the same file | they change together |
| a test helper several files' tests need | the lowest file that needs it, `pub` | imports still point one way |

What goes wrong with the wrong split: files by kind ("types.zig", "utils.zig") make every change touch several
files; files that import each other can't be understood, or tested, alone.

## In the game

Ten files instead of one. Nothing about the race changed: the same output, the same 94 tests (95 counting the block
that pulls them in), and every function where its job is. From here on, each page shows the game's files as tabs;
the ones a step changes are the ones to look at.

```sh
zig build test --summary all
```

```text
Build Summary: 3/3 steps succeeded; 95/95 tests passed
```

The game, file by file (or copy `code/steps/33-files`):

::: code-group
<<< @/code/steps/33-files/src/main.zig [main.zig]
<<< @/code/steps/33-files/src/race.zig [race.zig]
<<< @/code/steps/33-files/src/course.zig [course.zig]
<<< @/code/steps/33-files/src/field.zig [field.zig]
<<< @/code/steps/33-files/src/road.zig [road.zig]
<<< @/code/steps/33-files/src/text.zig [text.zig]
<<< @/code/steps/33-files/src/input.zig [input.zig]
<<< @/code/steps/33-files/src/map.zig [map.zig]
<<< @/code/steps/33-files/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. It's long: almost everything moved. Only for comparing: copy the
files above.

<<< @/code/diffs/33-files.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal-game/33-one-file-per-job) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
