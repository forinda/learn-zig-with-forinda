---
title: "Compaction"
description: "Check your understanding of garbage in a log, rewriting live records, atomic renames and crashes during compaction."
group: "A key-value database"
order: 4
layout: /src/layouts/lesson.tscl
steps: true
minutes: 20
step: 04-compaction
competency: "I can design a storage engine and its API"
---

# Compaction

**Read first:** [Compaction](/projects/kv-database/04-compaction) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is the copy synced before the rename?
- [ ] To make the rename faster
- [x] So the copy's data is on the disk before data.kv names it; otherwise a power cut could leave data.kv naming an empty file
- [ ] Windows requires it
- [ ] To release the lock

Order the writes so that every moment of a crash leaves something whole.
:::

::: quiz A crash happens after the copy is written but before the rename. What does the next open do?
- [ ] Uses the copy
- [x] Uses the old log, which is whole, and deletes the copy
- [ ] Fails: two logs
- [ ] Merges them

Until the rename, the old log is the database.
:::

::: quiz Why is the old log closed before the rename?
- [ ] To flush it
- [x] Windows won't rename over a file that's open
- [ ] The rename needs the lock
- [ ] Closing frees the index

On Linux and macOS it wouldn't matter; the code works on all three.
:::

## Predict

On an empty database:

```sh
kv set a 1
kv set a 2
kv compact
```

::: quiz What does compact print?
- [ ] compacted: 28 bytes -> 28 bytes
- [x] compacted: 28 bytes -> 14 bytes
- [ ] compacted: 2 bytes -> 1 bytes
- [ ] compacted: 14 bytes -> 0 bytes

Each record is 12 bytes of header, 1 of key, 1 of value. One stays.
:::

## Fix it

```zig
const renamed = db.dir.rename(db.tmp_path, db.path, db.io);
```

```text
src/db.zig:108:31: error: member function expected 4 argument(s), found 3
/home/forinda/sdk/zig/lib/std/Io/Dir.zig:1096:5: note: function declared here
```

::: quiz What's missing?
- [ ] The old path
- [x] The folder to rename into: `db.dir.rename(db.tmp_path, db.dir, db.path, db.io)`; a rename can move a file between folders
- [ ] An allocator
- [ ] `try`

Here both are the same folder, which is what keeps the rename atomic.
:::

## Build it

### Exercise

Compact automatically: after a `put` or `delete`, if garbage is more than half the log and the log is over 1 MB,
compact. Tests first: writing one key 100 000 times keeps the log small; a small log is never compacted.

```sh
zig build test --summary all
```
