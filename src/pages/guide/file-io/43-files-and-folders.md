---
title: "Files and folders"
description: "Paths and the current folder, reading and writing whole files, streaming a file through a reader or writer, listing a folder, and the errors files bring."
group: "File I/O"
order: 1
step: 43-files
---

# Files and folders

Everything the game knows lives in its source code: two courses written as multi-line strings, rebuilt into the
program every time. To add a course you edit `course.zig` and compile again. And when the program ends, the season
ends with it: who won what is gone.

<img class="lesson-art" src="/art/agama-files.svg" alt="Agama, the course's lizard, sitting on a folder of course files" width="400" height="300" />

Files fix both. A course can be a text file anyone can write, and a season can be written down and read back next
time. This part is about that, starting with the simplest thing: reading and writing a file.

## Paths and the current folder

A file is found by its **path**: folder names and the file's name, joined by `/` (or `\` on Windows, which also
accepts `/`).

| Path | Means |
|---|---|
| `courses/heap-hill.txt` | **relative**: start from the current folder |
| `/home/ada/tour/courses/heap-hill.txt` | **absolute**: start from the top of the disk (`C:\...` on Windows) |

The **current folder** (the working directory) is the folder the program was started from, not the folder the
program's file is in. `zig build run` starts it from wherever you typed the command, so run it from the project
folder, where `courses/` is. Start it anywhere else and `courses/heap-hill.txt` points at nothing.

In Zig, a folder you have open is a `std.Io.Dir`, and every path is relative to one. `std.Io.Dir.cwd()` is the current
folder:

```zig
const dir = std.Io.Dir.cwd();
```

Like everything that waits on the world (the terminal, the clock), files go through `io`, which every call takes.

`std.fs.path` takes paths apart and puts them together, without touching the disk:

```zig
std.fs.path.stem("courses/heap-hill.txt")      // "heap-hill"
std.fs.path.extension("heap-hill.txt")         // ".txt"
std.fs.path.basename("courses/heap-hill.txt")  // "heap-hill.txt"
try std.fs.path.join(gpa, &.{ "courses", "heap-hill.txt" }) // "courses/heap-hill.txt", allocated
```

## A whole file at once

The simplest way to use a small file is all at once:

```zig
try dir.writeFile(io, .{ .sub_path = "course.txt", .data = "flat 4000\nclimb 2000 6\n" });
const text = try dir.readFileAlloc(io, "course.txt", gpa, .limited(64 * 1024));
defer gpa.free(text);
```

`writeFile` creates the file (or empties it, if it's there) and writes `data`. `readFileAlloc` allocates a slice
the size of the file and reads it all in; you free it.

The **limit** is not optional, and it matters: a file is input from outside, and nothing stops it being 4 GB. With
`.limited(64 * 1024)`, a bigger file is `error.StreamTooLong` instead of all your memory. Pick a limit from what the
file should be: a course is a few hundred bytes, so 64 KB is generous.

## A file as a stream

A whole file in memory is fine for small files. A big one (a log, a recording of a race) is better read a piece
at a time, through the same `std.Io.Reader` you've used on the terminal since Part 4:

```zig
const file = try dir.openFile(io, "course.txt", .{});
defer file.close(io);
var buffer: [4096]u8 = undefined;
var reader = file.reader(io, &buffer);
while (try reader.interface.takeDelimiter('\n')) |line| {
    // one line at a time; only 4096 bytes in memory, however big the file
}
```

Writing is the same the other way round, and, like the terminal, it needs a `flush` at the end, or the last
buffer-full never reaches the file:

```zig
const file = try dir.createFile(io, "out.txt", .{});
defer file.close(io);
var buffer: [4096]u8 = undefined;
var writer = file.writer(io, &buffer);
try writer.interface.print("flat {d}\n", .{4000});
try writer.interface.flush();
```

An open file is a resource, like memory: something has to give it back. `defer file.close(io)` right after the open
is the habit, exactly like `defer gpa.free(...)`.

That's why everything you learned about readers and writers carries over: a file, the terminal and (in the
Networking part) a network connection are all streams of bytes behind the same interface.

## Text files aren't quite the same everywhere

On Windows, lines in a text file often end with two bytes, `\r\n`, not just `\n`. Split such a file on `\n` and
every line keeps a `\r` at its end, invisible when printed:

```zig
// "flat 4000\r\nclimb 2000 6\n" split on '\n': "flat 4000\r", "climb 2000 6"
const line = std.mem.trimEnd(u8, raw_line, "\r");
```

`"4000\r"` isn't a number, so a parser that doesn't expect it fails on a file that looks perfectly fine. Trim it, or
treat `\r` as space ([A small lexer](/guide/file-io/46-a-small-lexer) does).

## When files go wrong

Files fail in ways memory doesn't, and each failure is an error you decide about:

| Error | Means | Usually |
|---|---|---|
| `error.FileNotFound` | no file (or folder) at that path | often fine: a first run, use defaults |
| `error.AccessDenied` | there, but you may not read or write it | tell the user |
| `error.IsDir` | that path is a folder | tell the user |
| `error.StreamTooLong` | bigger than your limit | refuse it |
| `error.NoSpaceLeft` | the disk is full (writing) | tell the user; don't lose the old file |

The game's rule: a file that's missing or broken is a note, never a crash. No `courses` folder means the built-in
courses, with a line saying so:

```zig
const dir = std.Io.Dir.cwd().openDir(io, "courses", .{ .iterate = true }) catch |e| {
    try err.print("note: no courses folder ({s}); racing the built-in courses\n", .{@errorName(e)});
    return &builtin_courses;
};
```

## Folders

`openDir` opens a folder; `.iterate = true` asks for permission to list it. Then `iterate()` gives its entries, one
at a time:

```zig
var entries = dir.iterate();
while (try entries.next(io)) |entry| {
    if (entry.kind != .file) continue;          // skip folders and links
    if (!std.mem.endsWith(u8, entry.name, ".txt")) continue;
    std.debug.print("{s}\n", .{entry.name});
}
```

```text
linker-loop.txt
compile-pass.txt
```

That order isn't alphabetical, and it isn't promised to be anything: it's however the disk happens to keep them, and
it differs between systems. Whenever the order matters (it does: it's the season's order), **sort** what you found.

`entry.name` is only good until the next call to `next`: copy it (`arena.dupe`) if you keep it.

The rest of what you'd do to a folder by hand is there too: `createDirPath` (a folder, and any missing folders on
the way), `deleteFile`, `deleteTree` (a folder and everything in it: careful), `rename`.

## Tests that use files

A test that writes files mustn't write into your project, and mustn't leave anything behind. `std.testing.tmpDir`
makes a fresh, empty folder for the test, and `cleanup` deletes it and everything in it:

```zig
test "every .txt in the folder is a course" {
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    try tmp.dir.writeFile(std.testing.io, .{ .sub_path = "heap-hill.txt", .data = "flat 1000\n" });
    // ... call the code under test with tmp.dir
}
```

That's one reason the game's functions take a `std.Io.Dir` rather than always using the current folder: a test can
hand them a different one.

::: tip Try it
Add a third course to `courses/`, say `heap-hill.txt` with a long climb in it, and run the game: it's in the season
and the course question without touching the code. Then rename the folder and run it again.
:::

## In the game

The courses come from files now. `course_files.zig` is new: every `.txt` in a folder is a course, named after its
file and sorted by name:

<<< @/code/steps/43-files/src/course_files.zig#load

The step ships a `courses` folder with the two courses that used to be built in (still built in, for when there's no
folder). `main.zig` loads them into `init.arena`, since they last as long as the program:

<<< @/code/steps/43-files/src/main.zig#load-courses

Because the number of courses is only known when the program runs, the season's lists became slices instead of
fixed-size arrays, and the course question lists whatever was found. A file in `courses/` that the season's unlock
rules don't mention drops the rules: the season is then just the list in order.

```text
season: Compile Pass > Heap Hill > Linker Loop > Route Planner
race 1: Heap Hill
6.0 km, 240 m of climbing; terrain: flat climb
```

And from another folder:

```text
note: no courses folder (FileNotFound); racing the built-in courses
```

The game's files (`course_files.zig` and `courses/` are new; `CoursePlan` moved to `course.zig`):

::: code-group
<<< @/code/steps/43-files/src/main.zig [main.zig]
<<< @/code/steps/43-files/src/course_files.zig [course_files.zig]
<<< @/code/steps/43-files/courses/compile-pass.txt [courses/compile-pass.txt]
<<< @/code/steps/43-files/courses/linker-loop.txt [courses/linker-loop.txt]
<<< @/code/steps/43-files/src/course.zig [course.zig]
<<< @/code/steps/43-files/src/season.zig [season.zig]
<<< @/code/steps/43-files/src/sim.zig [sim.zig]
<<< @/code/steps/43-files/src/race.zig [race.zig]
<<< @/code/steps/43-files/src/loop.zig [loop.zig]
<<< @/code/steps/43-files/src/keys.zig [keys.zig]
<<< @/code/steps/43-files/src/terminal.zig [terminal.zig]
<<< @/code/steps/43-files/src/screen.zig [screen.zig]
<<< @/code/steps/43-files/src/road.zig [road.zig]
<<< @/code/steps/43-files/src/field.zig [field.zig]
<<< @/code/steps/43-files/src/text.zig [text.zig]
<<< @/code/steps/43-files/src/input.zig [input.zig]
<<< @/code/steps/43-files/src/map.zig [map.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/43-files.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/file-io/43-files-and-folders) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
