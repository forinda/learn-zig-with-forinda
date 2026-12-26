---
title: "A C library: SQLite"
description: "Check your understanding of building SQLite from source, SQL, and SQLite's prepare/bind/step/finalize API."
group: "C libraries"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 52-sqlite
competency: "I can call a C library from Zig"
---

# A C library: SQLite

**Read first:** [A C library: SQLite](/guide/c-libraries/52-a-c-library-sqlite) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz SQLite's zip has no build.zig. How does the game build it?
- [ ] It can't: a dependency needs a build.zig
- [ ] It links the system's SQLite instead
- [x] b.dependency("sqlite", .{}).path("sqlite3.c") points at the C file, and the game's own build.zig compiles it with addCSourceFile
- [ ] zig fetch compiles it while downloading

A package can be only files; whoever depends on it decides how to build them.
:::

::: quiz Why is defer _ = c.sqlite3_finalize(stmt) written right after a successful prepare?
- [ ] finalize must be called before step
- [x] A statement holds SQLite's memory and locks; defer gives them back on every path out, errors included
- [ ] Zig requires a defer for every C call
- [ ] So the statement can be reused

The same habit as `defer gpa.free(...)`: C resources need giving back too.
:::

::: quiz The game binds text with SQLITE_STATIC (null). When is that safe?
- [ ] Always: SQLite copies text anyway
- [x] When the bound bytes stay alive until the statement is done: here it's stepped and finalized inside the function
- [ ] Only for string literals
- [ ] Never: only SQLITE_TRANSIENT is safe

`SQLITE_TRANSIENT` (copy it) is -1 as a function pointer, which Zig refuses for aarch64 targets: an unaligned address.
:::

## Predict

```zig
const db = try open(":memory:");
defer close(db);
try add(db, .{ .race = 1, .course = "Compile Pass", .rider = "Heap", .time_s = 1270 });
try add(db, .{ .race = 2, .course = "Compile Pass", .rider = "Flush", .time_s = 1290 });
try add(db, .{ .race = 3, .course = "Compile Pass", .rider = "Heap", .time_s = 1250 });
try add(db, .{ .race = 4, .course = "Compile Pass", .rider = "Buffer", .time_s = 1310 });
try add(db, .{ .race = 5, .course = "Linker Loop", .rider = "Heap", .time_s = 1300 });
// select course, count(*) from results group by course order by course
```

::: quiz What rows does the query give?
- [ ] Compile Pass 1, Linker Loop 1
- [x] Compile Pass 4, Linker Loop 1
- [ ] Heap 3, Flush 1, Buffer 1
- [ ] five rows, one per race

`group by course` folds each course's rows into one, and `count(*)` counts them.
:::

## Fix it

`build.zig`, translating the headers:

```zig
const c_h = b.addTranslateC(.{ .root_source_file = b.path("src/c/c.h"), .target = target, .optimize = optimize });
sim.addImport("c", c_h.createModule());
```

```text
error: translation failure
src/c/c.h:3:10: error: 'sqlite3.h' not found
```

::: quiz What's missing?
- [ ] sqlite3.c hasn't been compiled yet
- [ ] c.h must include "sqlite3.c" instead
- [x] c_h.addIncludePath(sqlite.path("")): translate-c must be told where the package's sqlite3.h is
- [ ] zig fetch must be run again

`#include "sqlite3.h"` is looked up in the include paths, and the package's folder isn't one until you add it.
:::

## Build it

### Exercise

A `courses` table: when the game starts, each course it loaded is put in `courses (name text primary key, km real,
climb_m integer)`, replacing what was there for that name (`insert or replace`). Raw C calls, in `results.zig`, values
bound. Tests first (`:memory:`): two courses go in, and loading the same course twice leaves one row.

```sh
zig build test --summary all
```
