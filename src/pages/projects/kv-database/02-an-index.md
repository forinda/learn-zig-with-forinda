---
title: "An index"
description: "Finding a key without reading everything: an in-memory hash index from key to file position, built by reading the log once on open, what it costs in memory and start-up time, and measuring it against a scan."
group: "A key-value database"
order: 2
step: 02-index
---

# An index

A `get` that reads the whole log gets slower with every change ever made. A real database answers in about the
same time whether it holds a hundred keys or a hundred million. The difference is an **index**: a structure that
says where something is, so you go straight there.

## Where each value is

The log doesn't move: a record, once written, stays at the same position in the file forever. So the index only has
to remember, for each key, where its latest value starts and how long it is:

<<< @/code/projects/kv/steps/02-index/src/db.zig#location

and keep that in a hash map from key to `Location` ([hash maps](/guide/memory/20-hash-maps), Part 4). A `get` is
then one look in the map and one read of exactly those bytes, at that position:

<<< @/code/projects/kv/steps/02-index/src/db.zig#get

`readPositionalAll` reads at a given offset without moving any "current position" in the file, so nothing else
needs to know it happened. Both the index and the file are now inside `Db`, the database as one value: `open`,
`get`, `put`, `delete` and `close`.

## Built on open

The index lives in memory, so it's gone when the program ends. Every `open` rebuilds it: read the log once, start
to end, and for each record, the key now lives at that record's value (or, for a tombstone, nowhere):

<<< @/code/projects/kv/steps/02-index/src/db.zig#open

Keys go into the map as copies the index owns (`gpa.dupe`), because each record's memory is freed at the end of the
loop. Writing keeps it up to date the same way, after each append:

<<< @/code/projects/kv/steps/02-index/src/db.zig#append

This design is **Bitcask**'s, from the Riak database: the log on disk, every key in a hash map in memory, each
pointing at its latest value. It has two costs, and they're worth knowing before choosing it.

- **Memory: every key, always.** The values stay on disk, but the index holds a copy of every key, its location
  (16 bytes), the slice pointing at the key (16 more) and the map's own overhead. Millions of short keys fit easily;
  billions don't.
- **Start-up: reading the whole log.** Every open reads every record ever written, including overwritten ones.
  [Compaction](/projects/kv-database/04-compaction) keeps that in check.

## Measured

`zig build bench -Doptimize=ReleaseFast` writes 100 000 keys, then times a `get` both ways:

<<< @/code/projects/kv/steps/02-index/src/bench.zig#measure

```text
100000 keys, a 3473 KB log
one get, reading the whole log: 8627 us
one get, through the index:     1257 ns
opening it (building the index): 29 ms
```

Through the index, a `get` is about 6800 times faster: 1.3 µs, most of it the read itself, against 8.6 ms to read
3.5 MB. A hash map lookup takes about the same time however many keys it holds; the scan grows with the log.
Opening costs 29 ms, once.

(These numbers are with the file in the operating system's **page cache**: recently used file data kept in memory,
so a read doesn't reach the disk. A cold read from an SSD adds tens of microseconds; from a spinning disk, several
milliseconds. The index still means one read instead of all of them.)

A test checks the index against the slow way for every key, after 500 random puts and deletes: whatever the log
says, the index agrees.

::: tip Try it
Change the bench to a million keys. How do the get times and the open time change? Roughly how much memory does the
index take (`/usr/bin/time -v` shows the most it used, on Linux)?
:::

## In the project

`src/db.zig` is new: the `Db`. `main.zig` opens one and calls it:

<<< @/code/projects/kv/steps/02-index/src/main.zig#commands

The project's files (`db.zig` and `bench.zig` are new; `main.zig` and `build.zig` changed):

::: code-group
<<< @/code/projects/kv/steps/02-index/src/db.zig [db.zig]
<<< @/code/projects/kv/steps/02-index/src/main.zig [main.zig]
<<< @/code/projects/kv/steps/02-index/src/bench.zig [bench.zig]
<<< @/code/projects/kv/steps/02-index/build.zig [build.zig]
<<< @/code/projects/kv/steps/02-index/build.zig.zon [build.zig.zon]
<<< @/code/projects/kv/steps/02-index/src/log.zig [log.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/kv/diffs/02-index.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/kv-database/02-an-index) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
