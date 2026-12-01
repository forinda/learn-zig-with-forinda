# Part 8: File I/O Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The game reads and writes files: courses from a folder, a season saved as JSON, best times in a binary file
(the first taste of byte layouts for the Socket.IO capstone), and a richer course format read by a small lexer. Light:
each step adds well under 150 lines of game code.

**Architecture:** As Parts 6 and 7: guide pages `src/pages/guide/file-io/43-..46-*.md`, lessons
`src/pages/learn/file-io/43-..46-*.md` (Stretch in 46), code steps `code/steps/43-..46-`, files as a code group.
Step folders may ship data files (`courses/*.txt`); the game runs from its project folder (`zig build run`).

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md (File I/O; "concepts from ziglings"; "the ending is
Socket.IO"; "more projects after the course").

## Global Constraints

- Zig 0.17.0; `check-steps` on three systems, no terminal. Missing files never crash the game: built-in fallbacks.
- Files the game writes go next to it (`save.json`, `best.bin`); tests write into a temporary folder
  (`std.testing.tmpDir`) and never touch the project.
- Every snippet and output real; Zig blocks ≤ 15 lines; no AI attribution.

## Verified 0.17 facts (planning probe)

- `const dir = std.Io.Dir.cwd();` `dir.writeFile(io, .{ .sub_path = "course.txt", .data = text })`,
  `dir.readFileAlloc(io, "course.txt", gpa, .limited(1 << 20))`, `dir.openFile(io, path, .{})` →
  `error.FileNotFound`; `createFile`, `createDirPath`, `openDir`, `iterate`, `deleteFile`.
- `std.json.Stringify.value(v, .{}, &writer)` → `{"course":"Compile Pass","time_s":1303,"rider":72}` (a `u8` is a
  number); `std.json.parseFromSlice(T, gpa, text, .{})` with `.deinit()`.
- `std.unicode.utf8CountCodepoints("René")` is 4 (`.len` 5).
- Labeled switch: `sw: switch (state) { .start => continue :sw .word, ... }`.

## Review Focus

1. A missing or unreadable `courses/` folder, `save.json` or `best.bin`: the game carries on with defaults and a note.
2. A corrupt save (bad JSON, wrong version, truncated binary, wrong magic bytes): an error with a clear note, never a
   crash or a silently wrong season.
3. Writes are safe: write to a temporary file, then rename over the old one, so a crash mid-write leaves the old save.
4. Round trips: what's saved loads back equal (JSON and binary), tested in a temporary folder.
5. The lexer's errors give a line and column, and a did-you-mean (edit distance from Part 5).

---

### Task 1: Code steps 43–46

- **43-files** — courses from files: `courses/compile-pass.txt`, `linker-loop.txt` ship with the step; `loadCourses`
  reads every `.txt` in `courses/` (`openDir` + `iterate`, `readFileAlloc`), named by file; missing folder → the
  built-in two, with a note. Tests (tmpDir): two files load as two courses; an empty folder gives the built-ins.
- **44-json-save** — the season saved: standings and races done in `save.json` (`std.json`), with a `version` field;
  loaded at start ("welcome back: 3 races, Heap leads"); written safely (temp file, then rename). Tests: round trip;
  a newer version is refused with a note; bad JSON is a note, not a crash.
- **45-binary-file** — best times in `best.bin`: magic bytes `TTBT`, a version byte, a big-endian record count, then
  records written field by field with `inline for` over a struct's fields (`writeInt`/`readInt`). Tests: round trip;
  wrong magic → `error.NotABestFile`; truncated → `error.EndOfStream`.
- **46-lexer** — a richer course format: `#` comments, a quoted course name, units (`2 km`, `400 m`, `6%`), read by a
  lexer written as a labeled-switch state machine; errors with line and column and a did-you-mean for terrain words;
  names counted in characters, not bytes (UTF-8). Tests: tokens for a sample; each error with its position.

### Task 2: Guide pages 43–46

`43-files-and-folders.md` (paths, the current folder, open/read/write/create, whole files vs streaming, iterating a
folder, errors), `44-saving-as-json.md` (std.json both ways, versions, safe writes), `45-binary-files.md` (magic
bytes, versions, byte order, `inline for` over fields, corrupt input), `46-a-small-lexer.md` (tokens, a state
machine with labeled switch, positions in errors, UTF-8).

### Task 3: Lessons 43–46

Competencies: 43, 44 "I can read and write files safely"; 45 "I can save data as JSON and load older versions of it"
becomes "I can save data in a file format of my own, text or binary" (course.ts updated); 46 the same. Exercises: 43
a course folder given on the command line; 44 load a version-1 save into version 2 (a migration); 45 a checksum at the
end of `best.bin`; 46 a `repeat 3 { ... }` block in the course format. Stretch (46): your own course file format
feature, documented, with tests.

### Task 4: Art

public/art/agama-files.svg: Agama with a folder of course files.

### Task 5: Check and PR

All checks; self-review against the Review Focus; PR with rulings.
