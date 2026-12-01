---
title: "A log"
description: "What a storage engine is, why a database appends instead of overwriting, a record format with a checksum laid out byte by byte, tombstones for deletions, and reading a key from the whole log."
group: "A key-value database"
order: 1
step: 01-log
---

# A log

In [Part 10](/guide/c-libraries/52-a-c-library-sqlite) the game stored its results in SQLite: you asked for rows,
and they were there the next day, even if the computer crashed in between. This project builds the part of a
database that makes that true, the **storage engine**: how data is laid out in a file, found again, and kept safe.
It's called `kv`, a **key-value database**. You store a value under a key (`colour` → `blue`), and ask for it
back by its key. No tables, no SQL: the part underneath them.

<img class="lesson-art" src="/art/agama-kv.svg" alt="Agama, the course's lizard, pointing at an open ledger, with a key above it" width="400" height="300" />

By the end of five steps, `kv` is a library with an index, crash recovery, compaction and locks
([A library](/projects/kv-database/05-a-library)), and the next project, a Redis-compatible server, stores its data
in it. This project
builds on [File I/O](/guide/file-io/45-binary-files) (binary files), [Memory](/guide/memory/20-hash-maps) (hash maps
and who owns what), and [The build system](/guide/build-system/50-dependencies-and-cross-compiling) (packages).

## Append, never overwrite

The obvious design is a file with one place for each key, and `set` writes the new value over the old one. It has
a problem: a crash halfway through that write leaves the old value half replaced, and both are gone.

So most databases do something else first: they **append**. Every change is added to the end of a file, called the
**log**, and nothing already written is ever changed. Setting `colour` twice adds two records; the second is the
one that counts. A crash can only damage the record being written at that moment, at the end, and everything before
it is exactly as it was. SQLite has one of these (its write-ahead log), and so do PostgreSQL, Kafka and most of the
databases you've heard of. For `kv`, the log is the whole database, as in Bitcask, the storage engine this design
is named after.

Appending is also fast. Disks (and SSDs) are quickest when they write in one place, one block after another,
rather than jumping around the file.

## A record

Each change is one **record**. Its layout on disk is fixed, so a program can read it back byte by byte:

<<< @/code/projects/kv/steps/01-log/src/log.zig#format

The two lengths say where the key ends and the value ends: a file has no lines or gaps of its own, and these numbers
are how the next record is found. **Little-endian** means the smallest byte comes first (the number 6 as four bytes
is `06 00 00 00`), as [binary files](/guide/file-io/45-binary-files) did in Part 8. Fixing the order means a log
written on one machine reads correctly on another.

A deletion can't just remove the key's records: nothing in the log is ever changed. So deleting appends a record
too, a **tombstone**: the key, and a value length of `0xFFFFFFFF` meaning "gone". Reading the log, a tombstone
hides everything before it for that key.

### A checksum

The first four bytes are a **checksum**: a number computed from the rest of the record. Reading the record back, the
number is computed again, and if the two differ, the record isn't what was written. A disk returning a damaged
block, or a write cut off halfway, is found instead of returned as data.

`kv` uses **CRC-32**, the checksum in Zip files, PNG images and Ethernet frames: `std.hash.Crc32`. It catches
every change of one bit, every burst of changed bits up to 32 bits long, and all but about one in four billion
other changes. It doesn't protect against someone changing the file on purpose (they would recompute it); for that
you'd use a cryptographic hash. It's there to catch accidents, quickly.

Writing one:

<<< @/code/projects/kv/steps/01-log/src/log.zig#write

The header is built in a 12-byte array, the lengths first, then the checksum over them and the key and value, then
written out with them.

### Looking at the bytes

```sh
zig build run -- set colour blue
zig build run -- set colour green
zig build run -- del colour
xxd data.kv
```

```text
00000000: 58be f454 0600 0000 0400 0000 636f 6c6f  X..T........colo
00000010: 7572 626c 7565 ee59 17c0 0600 0000 0500  urblue.Y........
00000020: 0000 636f 6c6f 7572 6772 6565 6e95 6136  ..colourgreen.a6
00000030: 7e06 0000 00ff ffff ff63 6f6c 6f75 72    ~........colour
```

`xxd` shows a file's bytes in hexadecimal, sixteen to a line, with the printable ones on the right. The first
record is `58be f454` (its checksum), `0600 0000` (a key of 6 bytes), `0400 0000` (a value of 4), then
`colour` and `blue`: 22 bytes. The second record starts straight after with its own checksum, `ee59 17c0`.
The third ends `ffff ffff` and `colour`, with no value: the tombstone.

## Reading it back

Reading a record is the same in reverse: the header, then exactly as many bytes as the lengths say:

<<< @/code/projects/kv/steps/01-log/src/log.zig#next

Two details come from earlier parts. `takeArray` returns a pointer into the reader's buffer, which the next read
reuses, so the header is copied out first (`.*`): the stale-slice bug from [WebSocket](/guide/networking/59-websocket).
And a log that ends in the middle of a record gives `error.Truncated`, not a crash. What to do about that is
[Crash safety](/projects/kv-database/03-crash-safety)'s subject.

A `get` then reads every record, start to end, and keeps the last value for its key:

<<< @/code/projects/kv/steps/01-log/src/log.zig#find

```text
$ zig build run -- get colour
green
```

It works, and it reads the whole log for every `get`. A log of a million changes is read in full to find one key.
The [next step](/projects/kv-database/02-an-index) fixes that.

::: tip Try it
Set a few keys, then open `data.kv` in `xxd` and find each record by hand, using its lengths. Then change one
byte of a value with a hex editor (or `printf` and `dd`) and run `get`.
:::

## In the project

`src/log.zig` is the format, and `src/main.zig` the commands: `set` and `del` append, `get` reads:

<<< @/code/projects/kv/steps/01-log/src/main.zig#commands

<<< @/code/projects/kv/steps/01-log/src/main.zig#append

The project's files:

::: code-group
<<< @/code/projects/kv/steps/01-log/src/log.zig [log.zig]
<<< @/code/projects/kv/steps/01-log/src/main.zig [main.zig]
<<< @/code/projects/kv/steps/01-log/build.zig [build.zig]
<<< @/code/projects/kv/steps/01-log/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/kv-database/01-a-log) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
