---
title: "Crash safety"
description: "What a crash leaves behind, the page cache, torn records and how a checksum and the lengths find them, recovering on open, what fsync promises and what it costs, and group commit."
group: "A key-value database"
order: 3
step: 03-crash-safety
---

# Crash safety

A database earns its name when something goes wrong. The program is killed, the operating system crashes, the power
goes. Afterwards, every change it said was saved must still be there, and nothing must be read back wrong. This step
makes `kv` able to promise that, and measures what the promise costs.

## Where a write goes

`writePositionalAll` returning doesn't mean the bytes are on the disk. The operating system copies them into the
**page cache** (memory it keeps for file data) and returns at once. It writes them to the disk later, usually
within a few seconds, together with other writes. That's why writing is fast, and it decides what each kind of
crash can lose:

| What happens | The page cache | What's lost |
|---|---|---|
| The program crashes or is killed | survives: it belongs to the operating system | nothing that was written |
| The operating system crashes, or the power goes | gone | anything written in the last few seconds that hadn't reached the disk |

### Killing the program

`kv load 100000` writes 100 000 keys. Killed after three seconds with `SIGKILL` (which a program can't catch or
delay), on Linux:

```sh
timeout -s KILL 3 kv load 100000
kv get key605
kv get key606
```

```text
some value
(not found)
```

The log was 16 858 bytes: exactly 606 whole records (10 of 26 bytes for key0 to key9, 90 of 27, 506 of 28), and no
part of a 607th. Each record is written with one system call, and the kernel finishes a system call even if the
program is killed during it. So a killed program loses nothing it wrote.

### A torn record

A power cut is different: the disk may have written some of a record and not the rest, or written a block with
damage in it. That's a **torn record**. It can't be made with `kill`, so it's made by hand, by cutting a log in the
middle of its last record:

```sh
kv set colour blue                         # the log was 16 858 bytes, now 16 880
head -c 16870 data.kv > cut.kv && mv cut.kv data.kv
kv get colour
```

```text
recovered: cut 12 bytes of an unfinished record off the end of the log
(not found)
```

The last 12 bytes were the start of the `colour` record: its header, and no key. `open` found it, removed it, and
carried on with everything before it.

## Recovering on open

Opening already reads every record to build the index. Now it also decides where the log really ends: at the first
record that isn't whole and correct.

<<< @/code/projects/kv/steps/03-crash-safety/src/db.zig#open

Two checks find a torn record:

- **The lengths against the room left.** A record whose lengths reach past the end of the file was cut off. This is
  checked before reading the key or value, and it matters: a damaged length could say 4 000 000 000 bytes, and
  without the check `next` would try to allocate that.
- **The checksum.** A record that's all there but has a changed byte fails it.

Then the leftovers are cut off the file (`setLength`), so the next record is written straight after the last good
one, and that's made durable with `sync`. Without the cut, new records would land after the damaged bytes, and the
next open would stop at the damage and never see them.

The tests try every way the last record can be damaged, not a few examples: cut at every byte, and every single bit
flipped:

<<< @/code/projects/kv/steps/03-crash-safety/src/db.zig#test-cut

Why only the last record? Because the log is only ever appended to: a crash can only catch the record being written.
Damage in the middle of the log, from a failing disk, is also found (the checksum fails), and everything after it is
dropped. A real database would report it loudly rather than quietly drop data; that's this project's Stretch.

## fsync: on the disk, now

To be safe from a power cut, a write must be on the disk before `put` returns. `File.sync` (the `fsync` system
call) does that: it waits until the disk says the file's data is stored. `kv` does it after every write, unless it's
opened with `.{ .sync = false }`.

It costs. `zig build bench -Doptimize=ReleaseFast` writes 1000 keys, on this machine's disk (ext4, Linux):

<<< @/code/projects/kv/steps/03-crash-safety/src/bench.zig#measure

```text
fsync each put:          5388078 ns a put
batches of 10, 1 fsync:  586570 ns a put
batches of 100, 1 fsync: 58660 ns a put
no fsync:                3025 ns a put
```

5.4 ms a put with `fsync`, 3 µs without: about 1800 times slower. Waiting for a disk is the most expensive thing
a database does, by far. (On a laptop SSD it may be well under a millisecond; on tmpfs, which is only memory, `fsync`
does nothing at all. Always measure on the disk you'll use.)

### Group commit

The cost is per `fsync`, hardly per byte. So write several changes together and wait once. That's **group commit**:

<<< @/code/projects/kv/steps/03-crash-safety/src/db.zig#batch

<<< @/code/projects/kv/steps/03-crash-safety/src/db.zig#append

Batches of 10 cost about a ninth as much per put; batches of 100, about a ninetieth. Real databases batch the changes of many
clients that arrive at the same moment, so a busy server waits for the disk once for all of them. The trade-off is a
choice each database offers in some form:

| Setting | A power cut loses | Speed here |
|---|---|---|
| `fsync` every change | nothing that `put` returned for | 5.4 ms a change |
| `fsync` per batch | nothing that `putMany` returned for | 59 µs a change (batches of 100) |
| no `fsync` | the last few seconds | 3 µs a change |

Redis calls these `appendfsync always`, `everysec` and `no`. Which is right depends on what losing a few
seconds would mean: for a game's leaderboard, little; for a bank, everything.

A batch isn't a **transaction**, though. A power cut in the middle of a batch's write keeps the records before the
tear and drops the rest: half a batch. Making it all-or-nothing would need a record that marks the batch complete,
and recovery that drops batches without one. That's how a write-ahead log in SQLite or PostgreSQL makes transactions.

::: tip Try it
Run `zig build bench -Doptimize=ReleaseFast` in a folder on your own disk, then in `/tmp` (on Linux, often tmpfs).
:::

## In the project

`db.zig`'s `open` recovers, `append` syncs, and `putMany` is new. `log.next` takes the room left in the log.
`main.zig` has `kv load`, and says when it recovered.

The project's files (`db.zig`, `log.zig`, `main.zig` and `bench.zig` changed):

::: code-group
<<< @/code/projects/kv/steps/03-crash-safety/src/db.zig [db.zig]
<<< @/code/projects/kv/steps/03-crash-safety/src/log.zig [log.zig]
<<< @/code/projects/kv/steps/03-crash-safety/src/main.zig [main.zig]
<<< @/code/projects/kv/steps/03-crash-safety/src/bench.zig [bench.zig]
<<< @/code/projects/kv/steps/03-crash-safety/build.zig [build.zig]
<<< @/code/projects/kv/steps/03-crash-safety/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/kv/diffs/03-crash-safety.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/kv-database/03-crash-safety) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
