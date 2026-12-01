# Part 10: C Libraries Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The game uses C: first a small C file of its own, then SQLite (fetched by URL and hash, compiled from its
C source) for race results and a leaderboard, wrapped in a small Zig API so the rest of the game never sees a C
pointer. Light: one results table, a few queries.

**Architecture:** As Parts 6–9: guide pages `src/pages/guide/c-libraries/51-..54-*.md`, lessons
`src/pages/learn/c-libraries/51-..54-*.md` (Stretch in 54), code steps `code/steps/51-..54-`. C sources live in
`src/c/`; SQLite is a URL dependency in `build.zig.zon` (not vendored: 9 MB per step folder would be absurd).

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("C libraries": translate-c, C types, linking,
compiling C sources in build.zig, ownership across the boundary, wrapping a C API; the game: SQLite for results,
personal bests and a leaderboard).

## Global Constraints

- Zig 0.17.0; `check-steps` on three systems; every snippet and output run for real.
- The first build after cloning downloads SQLite once (`sqlite.org`), then it's in the global cache.
- The database file is `tour.db` next to the game, git-ignored; tests use `:memory:` or a `tmpDir`.
- Zig blocks ≤ 15 lines; no AI attribution.

## Verified 0.17 facts (planning probe)

- **`@cImport` is gone**: `error: invalid builtin function: '@cImport'`. C headers come in through the build:
  `b.addTranslateC(.{ .root_source_file = ..., .target, .optimize })`, then `.createModule()` and `addImport("c", ...)`.
- `mod.addCSourceFile(.{ .file = ..., .flags = &.{...} })`, `.link_libc = true` on the module.
- `zig fetch --save=sqlite https://sqlite.org/2026/sqlite-amalgamation-3540100.zip` →
  `.hash = "N-V-__8AAETTsABEodUZZFAyfdAm9hEyqBXuLw9pRSO0vFh9"`; the package has no build.zig:
  `b.dependency("sqlite", .{}).path("sqlite3.c")`.
- `sqlite3_open(":memory:", &db)`, `sqlite3_exec`, `prepare_v2`/`step`/`column_text` work; `std.mem.span` on
  `column_text`; version `3.54.1`; a cold build of `sqlite3.c` takes about 11 s, then cached.
- Cross-compiles with the C: `-Dtarget=x86_64-windows` (PE32+) and `aarch64-macos` (Mach-O) from Linux.

## Review Focus

1. A locked or unwritable `tour.db`, or a file that isn't a database: a note, and the game plays without results.
2. Text from SQLite outlives its statement only if copied: no slice of `sqlite3_column_text` kept after `step` or
   `finalize` (tested with the testing allocator and a second `step`).
3. Every statement is finalized and the database closed on every path, errors included (`defer`/`errdefer`).
4. Values go in through bound parameters, never pasted into SQL text (a rider named `Bobby'); drop table` is a test).
5. The schema has a version (`PRAGMA user_version`): an older file is upgraded, a newer one refused.

---

### Task 1: Code steps 51–54

- **51-c-from-zig** — `src/c/pace.c` + `pace.h`: `double pace_kmh(double metres, unsigned seconds)` and
  `int format_pace(char *buf, size_t len, double kmh)` (snprintf). Compiled in `build.zig`, the header translated;
  results show each finisher's average speed. Tests: values; a buffer too small (C's return value).
- **52-sqlite** — SQLite as a URL dependency, compiled from `sqlite3.c`; `tour.db` with a `results` table (season,
  race, course, rider, time_s); each finished race inserted, with raw C calls in one place. Tests (`:memory:`): a row in,
  a row out.
- **53-wrapping-c** — `db.zig`: `Db.open/close`, `exec`, `Statement` with `bind`, `step` returning a row or null,
  `columnText` copied into an allocator, errors from result codes with `sqlite3_errmsg`; the results code rewritten on
  it. Tests: errors; binding a hostile name; no leaks; statement finalized on error.
- **54-leaderboard** — queries: fastest five on a course, a rider's personal bests (GROUP BY), wins per rider; shown
  after each race; `PRAGMA user_version` with an upgrade from version 1 (no `season` column) to 2. Tests: each query
  on a known table; the upgrade; a newer version refused.

### Task 2: Guide pages 51–54

`51-calling-c.md` (why C, translate-c, C types: `c_int`, `[*c]`, `[*:0]`, `?*`, null-terminated strings and
`std.mem.span`, compiling C in build.zig, libc), `52-a-c-library-sqlite.md` (packages without build.zig, the
amalgamation, compile flags, SQL in brief, prepare/step/finalize), `53-wrapping-a-c-api.md` (result codes into errors,
ownership and lifetimes across the boundary, `defer` for C resources, bound parameters, SQL injection),
`54-queries-and-a-leaderboard.md` (SELECT with ORDER BY / GROUP BY / LIMIT, indexes, transactions, schema versions).

### Task 3: Lessons 51–54

Competencies: 51–52 "I can call a C library from Zig and build it with build.zig" (course.ts, from the existing ones);
53–54 "I can wrap a C API in safe, idiomatic Zig". Exercises: 51 a C function of your own (`gradient_label`); 52 a
`courses` table filled from the course files; 53 `Statement.columnInt` and `columnOptional`; 54 a `zig build stats`
option that writes its results into the database. Stretch (54): a `history` command showing one rider's races.

### Task 4: Art

public/art/agama-c.svg: Agama beside a big C-shaped block and a database drum.

### Task 5: Check and PR

All checks (CI fetches SQLite; first run slower); self-review against the Review Focus; PR with rulings.
