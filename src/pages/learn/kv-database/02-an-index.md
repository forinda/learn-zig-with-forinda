---
title: "An index"
description: "Check your understanding of a hash index over a log, what it costs, and what a get does with it."
group: "A key-value database"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 02-index
competency: "I can store data so it survives a crash"
---

# An index

**Read first:** [An index](/projects/kv-database/02-an-index) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does the index keep for each key?
- [ ] The key's value
- [x] Where its latest value starts in the log, and how long it is
- [ ] Every record ever written for it
- [ ] A copy of the whole record

Values stay on disk; the index says where.
:::

::: quiz What are the two costs of a Bitcask-style index?
- [ ] It slows down every write and needs a second file
- [x] Every key is held in memory, and every open reads the whole log to rebuild it
- [ ] It can't handle deletions, and it needs fsync
- [ ] None: it's free

Compaction keeps the second in check; the first decides how many keys fit.
:::

::: quiz Why does the index own copies of its keys?
- [ ] Hash maps can only store copies
- [x] Each record's memory is freed at the end of the loop that reads it; the map's keys must outlive that
- [ ] To make lookups faster
- [ ] So two Dbs can share them

Whoever stores a slice must make sure what it points at lives as long.
:::

## Predict

On an empty database:

```zig
try db.put("colour", "blue");
try db.put("colour", "green");
try db.put("size", "large");
try db.delete("size");
std.debug.print("{d}\n", .{db.index.count()});
```

::: quiz What does it print?
- [ ] 4
- [ ] 3
- [ ] 2
- [x] 1

One live key: `colour`. The log has four records; the index has what counts.
:::

## Fix it

```zig
const at = db.index.get(key);
const value = try gpa.alloc(u8, at.len);
```

```text
src/db.zig:51:43: error: optional type '?db.Location' does not support field access
src/db.zig:51:43: note: consider using '.?', 'orelse', or 'if'
```

::: quiz What's the right fix?
- [ ] `at.?.len`: the key is always there
- [x] `db.index.get(key) orelse return null`: a key that isn't in the index isn't in the database
- [ ] Make `Location` optional
- [ ] Use `getPtr` instead

`.?` would panic on every get of a missing key. Missing is a normal answer here.
:::

## Build it

### Exercise

A `kv keys` command that prints every live key, from the index alone (no reading the log after open). Then time it
against `kv list` from the last lesson on 100 000 keys. Tests first: deleted keys don't appear.

```sh
zig build test --summary all
```
