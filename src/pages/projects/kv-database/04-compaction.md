---
title: "Compaction"
description: "Garbage in an append-only log, rewriting only the live records, replacing a file atomically with a rename, what a crash in the middle leaves, and when to compact."
group: "A key-value database"
order: 4
step: 04-compaction
---

# Compaction

A log that's only appended to only grows. Set a key a thousand times and the log holds a thousand values, one of
which counts. Delete a key and its records stay, plus a tombstone. All of that is **garbage**: bytes on disk, read
on every open, that no `get` will ever return. **Compaction** gets rid of it: write a new log holding only what's
live, and swap it in for the old one.

## How much is garbage

The index knows every live record: its key, and its value's length. Everything else in the log is garbage:

```zig
pub fn garbage(db: *const Db) u64 {
    var live: u64 = 0;
    var entries = db.index.iterator();
    while (entries.next()) |e| live += log.header_len + e.key_ptr.len + e.value_ptr.len;
    return db.end - live;
}
```

## Copying what's live

Compaction walks the index, reads each live value, and writes it as a record in a new file, `data.kv.tmp`. A new
index is built as it goes, since every value moves:

<<< @/code/projects/kv/steps/04-compaction/src/db.zig#copy-live

The keys aren't copied again: the new index takes the same key memory the old one had (`e.key_ptr.*`). Then the
old index is freed with `deinit`, which frees the map's own memory but not the keys, now the new map's. Who owns
what, as in [Part 4](/guide/memory/17-the-stack-and-the-heap), decides which free happens where.

## Swapping it in: rename

The new log has to replace the old one without a moment where neither is whole. A **rename** does that. Renaming a
file over another one in the same folder is **atomic**: anyone looking sees the old file or the new one, never a mix,
and a crash leaves one or the other. It's the same temp-then-rename from [saving as JSON](/guide/file-io/44-saving-as-json)
in Part 8, now for a database:

<<< @/code/projects/kv/steps/04-compaction/src/db.zig#compact

The order matters, and each line is there for a crash at a particular moment:

| A crash... | leaves | and open... |
|---|---|---|
| while writing `data.kv.tmp` | the old log whole, a partial copy | uses the old log, deletes the copy |
| after `sync`, before the rename | the old log whole, a whole copy | the same: uses the old log, deletes the copy |
| after the rename | the new log | uses the new log |

The `sync` before the rename is what makes the last row true. Without it, the rename could reach the disk before the
copy's data did, and a power cut would leave `data.kv` naming a file with nothing in it.

Two smaller details. The old log is closed before the rename, because Windows won't rename over a file that's still
open; on Linux and macOS it wouldn't matter. And if the rename fails, the old log is opened again and still used, so
a failed compaction leaves a working database.

::: info One more fsync
For a rename to survive a power cut, the folder itself has to be synced (the rename is a change to the folder, not
the file). On Linux that means opening the folder and calling `fsync` on it. `kv` leaves it out (Windows has no
equivalent); the worst a power cut just after a compaction can do is undo it, and the old log is still whole.
:::

## Measured

`zig build bench -Doptimize=ReleaseFast` writes 10 000 keys ten times each, then compacts:

```text
before: 3217 KB, 2889 KB of it garbage
after:  327 KB, compacted in 22 ms
```

90% of the log was garbage, as you'd expect when every key was written ten times. After compaction the log is a
tenth of the size, and every open reads a tenth as much.

## When to compact

Compaction reads and writes every live record, so it's not free: running it after every change would cost more than
the garbage. Databases run it when garbage passes some share of the file, in the background, or at quiet times.
Bitcask, for one, merges a file once enough of it is dead, with the share as a setting. `kv` runs it when asked:

```text
$ kv set colour blue
$ kv set colour green
$ kv set size large
$ kv del size
$ kv compact
compacted: 82 bytes -> 23 bytes
$ kv get colour
green
```

Twenty-three bytes: one record, `colour` → `green`. The tombstone for `size` went too: with no older records
for it left anywhere, there's nothing for it to hide.

::: tip Try it
Load 10 000 keys (`kv load 10000`), then load them again, and compact. Compare `ls -l data.kv` before and after.
:::

## In the project

`db.zig` has `compact`, `copyLive` and `garbage`; `open` deletes a copy a crash left behind; `main.zig` has
`kv compact`.

The project's files (`db.zig`, `main.zig` and `bench.zig` changed):

::: code-group
<<< @/code/projects/kv/steps/04-compaction/src/db.zig [db.zig]
<<< @/code/projects/kv/steps/04-compaction/src/main.zig [main.zig]
<<< @/code/projects/kv/steps/04-compaction/src/bench.zig [bench.zig]
<<< @/code/projects/kv/steps/04-compaction/build.zig [build.zig]
<<< @/code/projects/kv/steps/04-compaction/build.zig.zon [build.zig.zon]
<<< @/code/projects/kv/steps/04-compaction/src/log.zig [log.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/kv/diffs/04-compaction.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/kv-database/04-compaction) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
