# Project 1: A Key-Value Database Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The first project after the thirteen parts, and the site's new **Projects** section. Learners build `kv`, a
small key-value database in the Bitcask style: an append-only log of checksummed records, an in-memory index, crash
recovery, fsync and group commit, compaction, and finally a library with a clean API that the next project (the Redis
server) stores its data in. It's what goes on inside SQLite, which they used in Part 10, at a size they can read.

**Architecture:** Site: a new section `projects` ("Projects") in `src/groups.ts`, one group per project ("A key-value
database"); concept pages in `src/pages/projects/kv-database/NN-*.md` ending with `## In the project`; lessons in
`src/pages/learn/kv-database/NN-*.md` under the same group in the Course (so lesson numbering and progress keep
working). Code: `code/projects/kv/steps/01-..05-*`, each a complete Zig project; diffs in `code/projects/kv/diffs/`.
The scripts (`check-steps`, `diff-steps`, `carry`) and the page rules learn about step roots other than
`code/steps/`.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("Decided (Felix, 2026-12-01): more projects after the
course" and "the first projects after the parts").

## Global Constraints

- Zig 0.17.0; every project step checked on Linux, macOS and Windows in CI; every snippet, output and timing run for
  real and quoted verbatim (timings with the machine and the filesystem: tmpfs makes fsync free).
- Zig blocks ≤ 15 lines; no AI attribution; small code: the whole database stays a few hundred lines.
- The file format is binary and documented on the page byte by byte; integers little-endian.

## Verified facts (planning probe, this machine, ext4 on /dev/sda2, ReleaseFast)

```text
sync=false 1000 writes: 1918 us total, 1 us each
sync=true 1000 writes: 4881793 us total, 4881 us each
```

On tmpfs the same probe gave 873 µs vs 1173 µs (fsync does nothing there): measure on a real disk.
`std.Io.File` has `sync`, `writePositionalAll`, `readPositionalAll`, `setLength`, `length`, `lock`; `std.hash.Crc32`
is CRC-32/ISO-HDLC; `Dir.rename` replaces atomically (Part 8's temp-and-rename).

## Review Focus

1. A record cut off anywhere (in the header, the key, the value, the checksum) is found on open, and the log is
   truncated to the last whole record; everything before it is intact.
2. A record whose bytes are all there but wrong (a flipped bit) fails its checksum and is treated as the end of the
   log, never returned as data.
3. Delete then reopen: the key stays deleted (a tombstone record), also after compaction.
4. Compaction interrupted before the rename leaves the old file whole and usable; after it, only live keys remain.
5. Two processes opening the same database: the second gets a clear error (a file lock), not a corrupted log.

---

### Task 1: Site and scripts for projects

- `src/groups.ts`: section `projects: 'Projects'`, groups `[{ title: 'A key-value database', icon: 'box' }]`; the Course
  (`learn`) groups are the parts followed by the projects. `src/course.ts`: `projects` list (slug, title, summary,
  builds-on part slugs, competencies); the test that ties groups to `course.ts` covers both.
- `tests/rules.ts`: a page's steps root comes from its folder (`guide/*` → `code/steps`, `projects/<slug>` and
  `learn/<project slug>` → `code/projects/<code slug>/steps`); project pages need `## In the project` instead of
  `## In the game`; lessons link to `/projects/...`. Fixture tests for a broken project page.
- `scripts/check-steps.ts` and `scripts/diff-steps.ts`: every step root (`code/steps`, `code/projects/*/steps`), diffs
  next to each root; `carry.ts` takes a step path. Tests for both roots.
- Start page and `src/pages/index.md`: a short "Projects" paragraph and link.
- Tests: `pnpm test` passes with an empty project; a project page in the wrong folder fails.

### Task 2: Code steps 01–05 (`code/projects/kv/steps/`)

- **01-log** — `kv set <key> <value>`, `kv get <key>`, `kv del <key>` on `data.kv`: an append-only log of records
  `[crc32 u32][key_len u32][value_len u32][key][value]`, little-endian, `value_len = 0xFFFFFFFF` a tombstone; `get`
  scans the whole log, the last record for a key wins. Tests: set/get/overwrite/delete; the encoding round-trips;
  the byte layout of one record matches the page.
- **02-index** — an in-memory index (`std.StringHashMap` key → offset and length), built by one scan on open; `get` is
  one positional read. Page measures get on 100 000 keys, scan vs index. Tests: index after reopen equals the log's
  last-wins view.
- **03-crash-safety** — open checks every record (length bounds, checksum) and truncates the log at the first bad one
  (`setLength`); `fsync` after each write, measured (the table above), then **group commit**: writes batched and one
  `fsync` per batch, measured. A real crash: a child process killed with SIGKILL mid-write (Linux/macOS; the page
  records it), and tests that cut the file at every byte offset of the last record and flip bits.
- **04-compaction** — rewrite live records to `data.kv.tmp`, `fsync`, rename over `data.kv`; file size before/after
  measured; tests: tombstones and overwritten values are gone, a crash before the rename (tmp left behind) is ignored
  and removed on open.
- **05-library** — `kv` becomes a package: `Db.open(io, gpa, dir, name)`, `get`, `put`, `delete`, `compact`, `close`;
  a file lock so a second opener gets `error.Locked`; an `Io.Mutex` so tasks in one process share a `Db`; the CLI is a
  thin program over it. Tests: two tasks writing at once; a second open fails; the API from another package via
  `build.zig.zon` path dependency (as Part 9's `bars`).

### Task 3: Project pages 01–05

`01-a-log.md` (what a storage engine is, why append-only, a record format with a checksum, binary layout byte by
byte, endianness), `02-an-index.md` (hash index vs scan, what the index costs in memory, Bitcask), `03-crash-safety.md`
(what a crash leaves behind, torn writes, checksums, fsync and what it promises, page cache, group commit, the numbers),
`04-compaction.md` (garbage in a log, rewriting live data, atomic rename, crashes during compaction), `05-a-library.md`
(an API others build on, ownership of returned bytes, locks between processes and between tasks, what SQLite adds:
B-trees, pages, transactions, WAL in SQLite itself). Each links the parts it builds on (8 File I/O, 4 Memory, 5 Data
structures, 9 The build system, 11 Many clients).

### Task 4: Lessons 01–05

Competencies (course.ts, projects): "I can store data so it survives a crash" (01–03), "I can design a storage engine
and its API" (04–05). Exercises: 01 a `kv list` command; 02 `kv keys` from the index; 03 a `--sync=batch|always`
option, measured; 04 compact automatically when garbage passes half the file; 05 an iterator over all live keys.
Stretch (05): the board from Tour stores its leaderboard in `kv` instead of SQLite.

### Task 5: Art

`public/art/agama-kv.svg`: Agama with a ledger book (the log) and a key.

### Task 6: Check and PR

All checks on three systems; the SIGKILL run recorded; self-review against the Review Focus; PR with rulings.
