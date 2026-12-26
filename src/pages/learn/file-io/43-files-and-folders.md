---
title: "Files and folders"
description: "Check your understanding of paths, reading and writing files, streaming, listing a folder and file errors."
group: "File I/O"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 43-files
competency: "I can read and write files safely"
---

# Files and folders

**Read first:** [Files and folders](/guide/file-io/43-files-and-folders) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz You run `zig build run` from your home folder, not the project folder. What does `courses/heap-hill.txt` point at?
- [ ] The file in the project's courses folder: paths start from the program's own folder
- [x] A courses folder in your home folder: a relative path starts from the current folder, where you ran the command
- [ ] Nothing: relative paths only work in tests
- [ ] The first heap-hill.txt anywhere on the disk

The current folder is where the program was started from. That's why the game says "no courses folder" when started
elsewhere.
:::

::: quiz Why does readFileAlloc take a limit like .limited(64 * 1024)?
- [ ] Files over 64 KB can't be read in Zig
- [ ] It's how much is read at a time
- [x] A file is outside input: without a limit, a huge file would take all your memory instead of being an error
- [ ] To make reading faster

Over the limit is `error.StreamTooLong`. Pick it from what the file should be.
:::

::: quiz A folder lists `linker-loop.txt` before `compile-pass.txt`. What should the game do about the order?
- [ ] Nothing: that's the order they were created in
- [ ] Nothing: the disk always lists them alphabetically
- [x] Sort them: the order isn't promised and differs between systems, and the season depends on it
- [ ] Read the folder twice and compare

Whenever the order matters, sort what you found.
:::

## Predict

```zig
std.debug.print("{s} {s}\n", .{
    std.fs.path.stem("courses/heap-hill.txt"),
    std.fs.path.extension("heap-hill.txt"),
});
```

::: quiz What does it print?
- [ ] courses/heap-hill txt
- [x] heap-hill .txt
- [ ] heap-hill.txt .txt
- [ ] heap-hill txt

`stem` drops the folders and the extension; `extension` keeps its dot.
:::

## Fix it

`loadCourses` with its file check shortened:

```zig
while (try entries.next(io)) |entry| {
    if (entry.kind != .file) continue;
    const text = try dir.readFileAlloc(io, entry.name, arena, .limited(64 * 1024));
    try found.append(arena, .{ .name = try courseName(arena, entry.name), .text = text });
}
```

```text
error: 'course_files.test.every .txt in the folder is a course, named by its file, in name order' failed:
       expected 2, found 3
```

::: quiz What's wrong?
- [ ] The folder wasn't opened with .iterate = true
- [x] Every file is loaded as a course, including notes.md: the .txt check is missing
- [ ] The list isn't sorted
- [ ] The limit is too small for three files

`if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".txt")) continue;` keeps only course files.
:::

## Build it

### Exercise

Let the player choose the courses folder: `zig build run -- my-courses` loads courses from `my-courses` instead of
`courses`, and with no argument it's `courses` as before. A folder that doesn't exist gives the usual note and the
built-in courses. Tests first, in a `tmpDir`: a folder inside it given by name loads its courses; a name that
doesn't exist gives no courses and no crash.

```sh
zig build test --summary all
```
