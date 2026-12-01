---
title: "Queries and a leaderboard"
description: "Asking a database questions: WHERE, ORDER BY, LIMIT, GROUP BY and aggregates; an index; transactions; and versioning a database's layout with user_version."
group: "C libraries"
order: 4
step: 54-leaderboard
---

# Queries and a leaderboard

Every race's winner is in `tour.db` now. The point of a database was that new questions would be cheap, so here are
three, each a `select`, each a function of a few lines on top of the wrapper. And because the database will outlive
this version of the game, it gets a version number of its own.

## Asking questions

A `select` describes the rows you want; SQLite finds them. The fastest three on a course:

```sql
select rider, time_s from results where course = ? order by time_s limit ?
```

| Part | Means |
|---|---|
| `where course = ?` | only rows for this course (bound, as always) |
| `order by time_s` | fastest first (`desc` for the other way round) |
| `limit ?` | no more than this many |

In Zig, a loop of `step` until there are no more rows, copying each row out:

```zig
var select = try db.prepare("select rider, time_s from results where course = ? order by time_s limit ?");
defer select.finalize();
try select.bindAll(.{ course, limit });
var rows: std.ArrayList(Time) = .empty;
while (try select.step()) {
    try rows.append(arena, .{ .rider = try select.text(arena, 0), .time_s = @intCast(select.int(1)) });
}
return rows.items;
```

The rows and their text go in an arena the caller frees in one go: a list of short-lived results is the arena's
favourite case.

```text
fastest on Compile Pass:
  1. 21:10  Flush
  2. 21:15  Buffer
  3. 21:33  Buffer
```

## Grouping

**`group by`** folds rows that share a value into one, and an **aggregate** sums up each group: `count(*)`,
`min(...)`, `max(...)`, `sum(...)`, `avg(...)`.

```sql
select rider, count(*) as wins from results group by rider order by wins desc, rider
select course, min(time_s) from results where rider = ? group by course order by course
```

The first is wins per rider, most first and then by name, so ties come out the same way every time. The second is a
rider's personal best on each course. In Zig they're the same loop as above, with different columns.

## An index

Without help, `where course = ? order by time_s` reads every row in the table, then sorts. Fine for a hundred rows;
slow for a million. An **index** is a sorted copy of some columns that SQLite keeps up to date, so it can jump
straight to a course's rows, already in time order:

```sql
create index results_by_course on results (course, time_s);
```

Queries don't change: SQLite decides by itself when an index helps. The cost is a little space, and a little time on
every insert. (One side effect: with this index, the leaderboard comes out sorted even without its `order by`. Don't
rely on that. Without `order by`, SQL promises no order at all, and the index could change.)

## Versions: the database outlives the code

The index and a new column (`day`, the date of each race) change the database's **layout**. But there are already
`tour.db` files out there, made by the last step's game, without either. The new game has to recognise an old file
and bring it up to date, the same problem as the JSON save's version in
[Part 8](/guide/file-io/44-saving-as-json), solved the same way: a version number in the file.

SQLite has a place for one: `pragma user_version`, a number stored in the file's header, 0 in a new file. The game
says what each version means:

| Version | Layout |
|---|---|
| 0 | a new file, or one from before versions: possibly the step 52 table, no version |
| 1 | the `results` table |
| 2 | `results` with a `day` column, and the index |

and `open` moves a file forward one version at a time:

```zig
var version = try userVersion(db);
if (version > schema_version) return error.NewerDatabase; // made by a newer game: don't guess
if (version == schema_version) return db;
try db.exec("begin");
errdefer db.exec("rollback") catch {};
if (version == 0) { ... create the table if it isn't there ...; version = 1; }
if (version == 1) { ... alter table results add column day text; create index ... }
try db.exec(std.fmt.comptimePrint("pragma user_version = {d}; commit", .{schema_version}));
```

Three ideas in that:

- **One step at a time.** Each version's change is written once, and a file from any version runs every step after
  it. Version 3, one day, is one more `if`.
- **A transaction.** `begin` ... `commit` makes the steps one change: either all of it happens or none does. If
  anything fails in between, `rollback` undoes the rest, and the file is as it was, not half upgraded.
- **Newer is refused.** Without that first check, a file from a future game would fall through every `if` and be
  stamped "version 2": quietly mislabelled, its new parts misread.

A database made by step 53's game, then opened by this one:

```text
2
1|Compile Pass|Heap|1279|
2|Compile Pass|Flush|1271|2026-12-01
```

The old row is kept, with no day (it wasn't recorded then); the new row has one. And a file stamped with a future
version:

```text
note: the results database can't be opened (NewerDatabase); results won't be kept
```

::: tip Try it
Play a few races, then `sqlite3 tour.db "explain query plan select rider, time_s from results where course =
'Compile Pass' order by time_s"`. It names the index it uses. Drop the index (`drop index results_by_course`) and
ask again.
:::

## In the game

`results.zig` gets the versioned `open`:

<<< @/code/steps/54-leaderboard/src/sim/results.zig#schema

and the three questions:

<<< @/code/steps/54-leaderboard/src/sim/results.zig#queries

After each race, the course's leaderboard, from every season played on this computer:

<<< @/code/steps/54-leaderboard/src/main.zig#leaderboard

The game's files (`results.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/54-leaderboard/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/54-leaderboard/src/main.zig [main.zig]
<<< @/code/steps/54-leaderboard/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/54-leaderboard/build.zig [build.zig]
<<< @/code/steps/54-leaderboard/build.zig.zon [build.zig.zon]
<<< @/code/steps/54-leaderboard/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/54-leaderboard/src/c/c.h [c/c.h]
<<< @/code/steps/54-leaderboard/src/c/pace.h [c/pace.h]
<<< @/code/steps/54-leaderboard/src/c/pace.c [c/pace.c]
<<< @/code/steps/54-leaderboard/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/54-leaderboard/src/stats.zig [stats.zig]
<<< @/code/steps/54-leaderboard/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/54-leaderboard/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/54-leaderboard/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/54-leaderboard/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/54-leaderboard/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/54-leaderboard/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/54-leaderboard/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/54-leaderboard/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/54-leaderboard/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/54-leaderboard/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/54-leaderboard/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/54-leaderboard/src/loop.zig [loop.zig]
<<< @/code/steps/54-leaderboard/src/keys.zig [keys.zig]
<<< @/code/steps/54-leaderboard/src/terminal.zig [terminal.zig]
<<< @/code/steps/54-leaderboard/src/screen.zig [screen.zig]
<<< @/code/steps/54-leaderboard/src/road.zig [road.zig]
<<< @/code/steps/54-leaderboard/src/input.zig [input.zig]
<<< @/code/steps/54-leaderboard/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/54-leaderboard.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/c-libraries/54-queries-and-a-leaderboard) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
