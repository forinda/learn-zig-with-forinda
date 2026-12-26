---
title: "A library"
description: "Check your understanding of a small public API, ownership of returned values, packages, file locks and a mutex."
group: "A key-value database"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-library
competency: "I can design a storage engine and its API"
---

# A library

**Read first:** [A library](/projects/kv-database/05-a-library) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does get return a copy the caller frees, instead of a slice into the database's memory?
- [ ] Copies are faster
- [x] A slice into the database would go stale when a later put or a compaction moved things
- [ ] Zig can't return slices
- [ ] So the caller can change it

A copy costs an allocation and is always safe.
:::

::: quiz What does the file lock protect against, and what doesn't it?
- [x] Another kv opening the same log; not a program that never asks for the lock (it's advisory)
- [ ] Any program writing the file
- [ ] Two tasks in the same program
- [ ] Power cuts

Tasks in one program are the mutex's job.
:::

::: quiz Why does compact call the private read instead of get?
- [ ] read is faster
- [x] compact already holds the mutex, and get would try to take it again and wait forever
- [ ] get frees the value
- [ ] read skips the lock file

A mutex that isn't reentrant can't be taken twice by the same task.
:::

## Predict

```zig
var first: kv.Db = try .open(io, gpa, dir, "data.kv", .{});
defer first.close();
var second: kv.Db = try .open(io, gpa, dir, "data.kv", .{});
```

::: quiz What happens at the second open?
- [ ] It waits until the first closes
- [ ] Both open, and share the file
- [x] It fails with error.Locked
- [ ] The first is closed

The lock is non-blocking: a clear error now beats a wait nobody expects.
:::

## Fix it

`kv.zig` with `Db` no longer marked `pub`:

```text
src/main.zig:62:15: error: 'Db' is not marked 'pub'
src/kv.zig:10:1: note: declared here
```

::: quiz What's wrong?
- [ ] main.zig must import db.zig directly
- [x] Only pub declarations can be used from another file: the program sees exactly what kv.zig makes public
- [ ] Db must be a function
- [ ] The module name is wrong

The public API is the list of `pub` names in the root file.
:::

## Build it

### Exercise

An iterator over every live key and value: `var it = db.iterator(); while (try it.next(gpa)) |entry| ...`, each
value the caller's to free. What happens if a `put` comes between two `next` calls? Decide, write it down in a doc
comment, and test it.

```sh
zig build test --summary all
```

## Stretch

Two ways to take this further:

- **Damage in the middle.** Today a bad record anywhere ends the log, and everything after it is dropped quietly.
  Make `open` tell the difference: a bad last record is a crash (cut it off), but a bad record with good ones after
  it is damage (refuse to open with `error.Corrupt`, saying where). Test both.
- **Back to Tour.** The board from Part 12 keeps its leaderboard in SQLite. Add `kv` to the game as a package, and
  store each course's best times in it instead: a key per course, a value in the binary format of
  [Part 8](/guide/file-io/45-binary-files).
