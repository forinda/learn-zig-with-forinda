---
title: "Crash safety"
description: "Check your understanding of the page cache, torn records, recovery on open, fsync and group commit."
group: "A key-value database"
order: 3
layout: /src/layouts/lesson.tscl
steps: true
minutes: 25
step: 03-crash-safety
competency: "I can store data so it survives a crash"
---

# Crash safety

**Read first:** [Crash safety](/projects/kv-database/03-crash-safety) in Projects. This lesson checks you understood it.

## Recall

::: quiz kv is killed with SIGKILL in the middle of kv load, without fsync. What is lost?
- [ ] Everything since the last fsync
- [x] Nothing it wrote: the writes are in the operating system's page cache, which survives the program
- [ ] The whole log
- [ ] The record being written, always

A power cut is what loses the page cache.
:::

::: quiz Why does open check a record's lengths against the bytes left in the file before reading its key?
- [ ] To make reading faster
- [x] A damaged length could say four billion bytes; without the check, open would try to allocate that
- [ ] The checksum needs the lengths first
- [ ] Zig requires it

Untrusted lengths are checked before they're used, in a file as on a network.
:::

::: quiz Why is group commit so much faster per change?
- [x] The cost is the fsync, hardly the bytes: one fsync for a hundred changes costs about the same as for one
- [ ] It skips the checksum
- [ ] It writes to the page cache only
- [ ] It compresses the records

5.4 ms per change with an fsync each, 59 µs in batches of 100, on this disk.
:::

## Predict

A log with `colour` → `blue` (22 bytes) and `size` → `large` (21 bytes), cut to 40 bytes:

```sh
head -c 40 data.kv > c && mv c data.kv
kv get size
kv get colour
```

::: quiz What does it print?
- [ ] An error: the log is damaged
- [x] recovered: cut 18 bytes of an unfinished record off the end of the log, then (not found), then blue
- [ ] large, then blue
- [ ] (not found) twice

The second record is 18 bytes short of whole: it's cut off, and the first is untouched.
:::

## Fix it

```zig
if (db.end < size) {
    db.recovered = size - db.end;
    try file.setLength(db.end);
```

```text
src/db.zig:51:21: error: member function expected 2 argument(s), found 1
/home/forinda/sdk/zig/lib/std/Io/File.zig:277:5: note: function declared here
```

::: quiz What's missing?
- [ ] The file's path
- [x] The `io` argument: `file.setLength(io, db.end)`, as every file operation in std.Io takes it
- [ ] A `try`
- [ ] `db.end` should be `size`

"Member function" counts the arguments after the value it's called on.
:::

## Build it

### Exercise

A `--sync=always|batch|never` option for `kv load`: `batch` writes in `putMany` batches of 100. Measure all three on
your disk with `kv load 2000` and `time`. Tests first: whatever the setting, the keys are all there after reopening.

```sh
zig build test --summary all
```
