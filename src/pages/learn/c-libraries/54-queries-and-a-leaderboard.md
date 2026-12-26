---
title: "Queries and a leaderboard"
description: "Check your understanding of SELECT with WHERE, ORDER BY, LIMIT and GROUP BY, indexes, transactions and schema versions."
group: "C libraries"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 54-leaderboard
competency: "I can compile C code with build.zig and wrap its API safely"
---

# Queries and a leaderboard

**Read first:** [Queries and a leaderboard](/guide/c-libraries/54-queries-and-a-leaderboard) in the Guide. This
lesson checks you understood it.

## Recall

::: quiz With the index on (course, time_s), the leaderboard came out sorted even without order by. Should you drop the order by?
- [ ] Yes: the index sorts it
- [x] No: without order by SQL promises no order, and a change to the index or the query plan would change it silently
- [ ] Yes, it's faster without
- [ ] Only for small tables

Say what you need. SQLite uses the index to make it fast either way.
:::

::: quiz Why does the upgrade run between begin and commit?
- [ ] SQLite requires a transaction for alter table
- [ ] So other programs can't read the file
- [x] So the steps are one change: if any fails, rollback leaves the file as it was, never half upgraded
- [ ] To make it faster

`errdefer db.exec("rollback")` undoes it on any error after `begin`.
:::

::: quiz What does pragma user_version hold?
- [ ] SQLite's version
- [ ] How many times the file was opened
- [x] A number the program chooses, kept in the file: here, the layout version (0 in a new file)
- [ ] The number of tables

SQLite leaves it to you, which makes it the natural place for a schema version.
:::

## Predict

The sample rows: Compile Pass won by Heap (1270), Flush (1290), Heap (1250), Buffer (1310); Linker Loop by Heap
(1300).

```sql
select rider, count(*) as wins from results group by rider order by wins desc, rider
```

::: quiz What are the rows?
- [ ] Heap 2, Buffer 1, Flush 1, Heap 1
- [x] Heap 3, Buffer 1, Flush 1
- [ ] Heap 3, Flush 1, Buffer 1
- [ ] Buffer 1, Flush 1, Heap 3

Grouped by rider (Heap's three wins across both courses together), most first, then ties by name.
:::

## Fix it

`open`, without its first check:

```zig
var version = try userVersion(db);
if (version == schema_version) return db;
try db.exec("begin");
```

```text
error: 'results.test.a version-1 database is upgraded, a newer one refused' failed:
       expected error.NewerDatabase, found .{ .handle = c.struct_sqlite3@39a49338 }
```

::: quiz What goes wrong for real, not just in the test?
- [ ] Nothing: a newer file opens fine
- [x] A file from a newer game falls through every upgrade step and is stamped version 2: mislabelled, its newer parts misread
- [ ] The transaction never commits
- [ ] The database is deleted

`if (version > schema_version) return error.NewerDatabase;` first: don't guess about a future you can't read.
:::

## Build it

### Exercise

Let `zig build stats -- 500` write its simulated races into the database too, as season 0 in a separate table
`simulated` (same columns), so the leaderboard can compare the player's seasons with the simulator's. Version 3 of the
layout adds the table; a version-2 file is upgraded. Tests first: the upgrade from 2 to 3; `stats` adds as many rows
as races.

```sh
zig build test --summary all
```

## Stretch

A `history` command: `zig build run -- --history Heap` prints every race Heap has won, newest first, with course, time
and day, then their personal bests, and exits. It uses only `results.zig` and the wrapper (no C), and has its own
tests on a `:memory:` database.
