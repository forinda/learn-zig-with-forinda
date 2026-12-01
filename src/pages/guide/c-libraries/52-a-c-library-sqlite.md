---
title: "A C library: SQLite"
description: "Fetching SQLite by URL and hash, compiling a library that has no build.zig, a little SQL, and SQLite's C API: open, prepare, bind, step, finalize, close."
group: "C libraries"
order: 2
step: 52-sqlite
---

# A C library: SQLite

The game keeps its season in a JSON file and its best times in a binary one. Both are whole files, rewritten each
time, and both answer one question. Ask a new question ("who has won most on Linker Loop this month?") and you're
writing a new file format. A **database** answers questions you think of later, and **SQLite** is the one that's
everywhere: in your phone, your browser, most desktop programs. It isn't a server; it's a C library that keeps a
whole database in one file. One C file, in fact.

## Fetching it

SQLite is published as the **amalgamation**: the whole library as one `sqlite3.c` (about 9 MB of C) and its
header, `sqlite3.h`, in a zip. It goes in as a dependency by URL, with `zig fetch`
([Dependencies](/guide/build-system/50-dependencies-and-cross-compiling)):

```sh
zig fetch --save=sqlite https://sqlite.org/2026/sqlite-amalgamation-3540100.zip
```

```zig
.sqlite = .{
    .url = "https://sqlite.org/2026/sqlite-amalgamation-3540100.zip",
    .hash = "N-V-__8AAETTsABEodUZZFAyfdAm9hEyqBXuLw9pRSO0vFh9",
},
```

Zig 0.17 unpacks a fetched package into a `zig-pkg/` folder in your project. It's a copy, rebuilt from the global
cache whenever it's missing, so it doesn't belong in git: add `zig-pkg/` to `.gitignore` before your first commit.
(This course learned that the hard way: 12 MB of SQLite went into a commit before anyone noticed.)

## A package with no build.zig

The zip has no `build.zig`: it's only C. That's fine. `b.dependency` still finds it, and `.path(...)` points at its
files, which the game's own `build.zig` compiles:

```zig
const sqlite = b.dependency("sqlite", .{});
sim.addCSourceFile(.{
    .file = sqlite.path("sqlite3.c"),
    .flags = &.{ "-DSQLITE_THREADSAFE=0", "-DSQLITE_OMIT_LOAD_EXTENSION", "-DSQLITE_DQS=0" },
});
```

The `-D` flags are SQLite's own **compile-time options**:
- `THREADSAFE=0` leaves out locking, since the game uses the database from one thread.
- `OMIT_LOAD_EXTENSION` leaves out loading plug-ins from disk.
- `DQS=0` turns off an old quirk where a misspelt column name in double quotes was quietly taken as a string.

Every big C library has options like these; its documentation lists them.

The header is translated with the game's own: `src/c/c.h` includes both, and translate-c is told where to find
`sqlite3.h`:

```zig
const c_h = b.addTranslateC(.{ .root_source_file = b.path("src/c/c.h"), .target = target, .optimize = optimize });
c_h.addIncludePath(sqlite.path(""));
sim.addImport("c", c_h.createModule());
```

The first build compiles 9 MB of C, about 11 seconds. After that it's cached, like everything else.

## SQL, briefly

A database holds **tables**: rows and named columns, like a spreadsheet with types. You talk to it in **SQL**:

```sql
create table if not exists results (
  race integer not null, course text not null, rider text not null, time_s integer not null
);
insert into results (race, course, rider, time_s) values (1, 'Compile Pass', 'Heap', 1270);
select rider, time_s from results where course = 'Compile Pass' order by time_s;
```

You say *what* you want, and SQLite works out how to get it. That's what makes later questions cheap: a new question
is a new `select`, not a new file format. [Queries and a leaderboard](/guide/c-libraries/54-queries-and-a-leaderboard)
asks a few.

## SQLite's C API

Five calls do almost everything:

| Call | Does |
|---|---|
| `sqlite3_open_v2(path, &db, flags, null)` | opens (or creates) a database file; `":memory:"` is one that lives in memory |
| `sqlite3_prepare_v2(db, sql, -1, &stmt, null)` | compiles one SQL statement, with `?` where values go |
| `sqlite3_bind_int64` / `_text(stmt, i, value, ...)` | puts a value in the `i`th `?` (counting from 1) |
| `sqlite3_step(stmt)` | runs it: `SQLITE_ROW` (a row to read, with `sqlite3_column_*`), or `SQLITE_DONE` |
| `sqlite3_finalize(stmt)`, `sqlite3_close(db)` | frees them |

Each returns a **result code**: `SQLITE_OK` (0), or a number saying what went wrong. Nothing is an error unless
you check, which is C's way. Here's adding a result, with C calls straight from Zig:

```zig
var stmt: ?*c.sqlite3_stmt = null;
const sql = "insert into results (race, course, rider, time_s) values (?, ?, ?, ?)";
if (c.sqlite3_prepare_v2(db, sql, -1, &stmt, null) != c.SQLITE_OK) return error.Sql;
defer _ = c.sqlite3_finalize(stmt); // every prepared statement is finalized, on every path
_ = c.sqlite3_bind_int64(stmt, 1, result.race);
_ = c.sqlite3_bind_text(stmt, 2, result.course.ptr, @intCast(result.course.len), static);
// ...the rider and the time the same way
if (c.sqlite3_step(stmt) != c.SQLITE_DONE) return error.Sql;
```

Things to notice:

- **Out-parameters.** C returns the statement through a pointer (`&stmt`), because the return value is taken by the
  result code. Zig passes `&stmt` to a `?*c.sqlite3_stmt`: the `?` because it's null until SQLite fills it in.
- **`defer` for C resources.** Memory isn't the only thing to give back. A statement holds SQLite's memory and
  locks; `defer sqlite3_finalize` gives them back on every path, errors included, the same habit as
  `defer gpa.free`.
- **Values are bound, not pasted into the SQL.** The SQL has `?`s; the values go in separately. Why that matters is
  [the next page](/guide/c-libraries/53-wrapping-a-c-api)'s.
- **Text with a length.** `bind_text` takes a pointer *and* a length, so a Zig slice needs no 0 at its end.

### Who owns bound text?

The last argument of `sqlite3_bind_text` says how long SQLite may rely on the bytes. `SQLITE_STATIC` (null) means
"they'll stay put until the statement is done: don't copy". `SQLITE_TRANSIENT` means "copy them now". Here
`SQLITE_STATIC` is right: the statement runs and is finalized inside the function, while `result`'s slices are alive.

`SQLITE_TRANSIENT` looked like the safe choice, and it was the first one tried. It's a C macro, `-1` cast to a
function pointer, and on Apple's ARM chips Zig refuses it, because a function's address can't be odd:

```text
error: pointer type '?*const fn (?*anyopaque) callconv(.c) void' requires aligned address
```

A C trick that's harmless in C is a type error in Zig. Thinking about who owns the bytes gave a better answer anyway.

### Opening can half-succeed

`sqlite3_open_v2` hands back a database handle even when it fails, and that handle must still be closed. And a file
that isn't a database at all opens fine: SQLite only notices at the first statement. So `open` creates the table
straight away, and any failure on the way closes the handle:

```zig
if (c.sqlite3_open_v2(path.ptr, &db, flags, null) != c.SQLITE_OK) {
    _ = c.sqlite3_close(db); // a handle comes back even when opening fails
    return error.CantOpen;
}
errdefer _ = c.sqlite3_close(db);
```

A `tour.db` that's really a text file gives a note, not a crash:

```text
note: the results database can't be opened (CantOpen); results won't be kept
```

::: tip Try it
Play three races, then look inside with SQLite's own command-line tool, if you have it: `sqlite3 tour.db "select *
from results"`. Then try a query of your own.
:::

## In the game

`build.zig` compiles SQLite into the rules module:

<<< @/code/steps/52-sqlite/build.zig#sqlite

`src/sim/results.zig` holds every C call to SQLite in the game:

<<< @/code/steps/52-sqlite/src/sim/results.zig#open

<<< @/code/steps/52-sqlite/src/sim/results.zig#add

`main.zig` opens `tour.db` and adds each race's winner:

<<< @/code/steps/52-sqlite/src/main.zig#add-result

```text
1|Compile Pass|Generic|1281
2|Linker Loop|Flush|1204
3|Route Planner|Errdefer|892
```

Only the winner is kept: the race doesn't record the other riders' finishing times, and a light game doesn't need
them.

The game's files (`results.zig` and `c/c.h` are new; SQLite itself comes from the dependency):

::: code-group
<<< @/code/steps/52-sqlite/build.zig [build.zig]
<<< @/code/steps/52-sqlite/build.zig.zon [build.zig.zon]
<<< @/code/steps/52-sqlite/src/c/c.h [c/c.h]
<<< @/code/steps/52-sqlite/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/52-sqlite/src/main.zig [main.zig]
<<< @/code/steps/52-sqlite/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/52-sqlite/src/c/pace.h [c/pace.h]
<<< @/code/steps/52-sqlite/src/c/pace.c [c/pace.c]
<<< @/code/steps/52-sqlite/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/52-sqlite/src/stats.zig [stats.zig]
<<< @/code/steps/52-sqlite/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/52-sqlite/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/52-sqlite/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/52-sqlite/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/52-sqlite/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/52-sqlite/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/52-sqlite/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/52-sqlite/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/52-sqlite/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/52-sqlite/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/52-sqlite/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/52-sqlite/src/loop.zig [loop.zig]
<<< @/code/steps/52-sqlite/src/keys.zig [keys.zig]
<<< @/code/steps/52-sqlite/src/terminal.zig [terminal.zig]
<<< @/code/steps/52-sqlite/src/screen.zig [screen.zig]
<<< @/code/steps/52-sqlite/src/road.zig [road.zig]
<<< @/code/steps/52-sqlite/src/input.zig [input.zig]
<<< @/code/steps/52-sqlite/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/52-sqlite.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/c-libraries/52-a-c-library-sqlite) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
