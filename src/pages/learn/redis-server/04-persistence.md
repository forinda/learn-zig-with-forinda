---
title: "Persistence"
description: "Check your understanding of AOF and RDB, writing through to kv, encoding expiry, loading on startup, and appendfsync."
group: "A Redis-compatible server"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 04-persistence
competency: "I can build a server that keeps state for many clients"
---

# Persistence

**Read first:** [Persistence](/projects/redis-server/04-persistence) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does a change go to the disk before memory?
- [ ] The disk is faster
- [x] If the disk write fails, the command fails and memory still matches what's on disk
- [ ] Memory can't be written first in Zig
- [ ] So reads come from the disk

The other order could answer a GET with a value a restart would lose.
:::

::: quiz What happens on startup to a key whose expiry passed while the server was down?
- [ ] It's loaded, and the sweep deletes it later
- [x] It's not loaded, and it's deleted from the disk
- [ ] It's loaded with its full TTL again
- [ ] Startup fails

The saved moment is in the past, so the key is already gone.
:::

::: quiz With appendfsync always, why was zedis 26 times slower than Redis on the same disk?
- [x] Each SET waited for its own fsync, one at a time; Redis covers many clients' writes with each fsync
- [ ] Zig's fsync is slower
- [ ] kv's checksums
- [ ] Redis doesn't really fsync

Five milliseconds each, one after another: 200 a second.
:::

## Predict

```text
SET token xyz PX 1500
(zedis stopped; started again two seconds later)
GET token
```

::: quiz What's the reply?
- [ ] xyz
- [x] nil (redis-cli prints an empty line)
- [ ] An error: the key's file is missing
- [ ] xyz, with a TTL of 1500 again

1.5 seconds ran out while the server was down.
:::

## Fix it

```zig
const v = decode(bytes);
if (v.expires_at != null and v.expires_at.? <= now) {
```

```text
src/store.zig:167:18: error: error union type '@typeInfo(@typeInfo(@TypeOf(store.decode)).@"fn".return_type.?).error_union.error_set!store.decode__struct_1130' does not support field access
src/store.zig:167:18: note: consider using 'try', 'catch', or 'if'
```

::: quiz What's wrong?
- [ ] decode needs an allocator
- [x] decode can fail (a value shorter than 8 bytes isn't one zedis wrote); `try decode(bytes)` gets the struct out of the error union
- [ ] expires_at isn't public
- [ ] The struct needs a name

The long type name is the compiler naming decode's return type: an error set or the struct.
:::

## Build it

### Exercise

`FLUSHALL`: delete every key, from memory and from the disk, and reply `+OK`. Then make it fast: deleting a million
keys one tombstone at a time is slow, so compact afterwards (or start a new log). Tests first: after FLUSHALL and a
restart, DBSIZE is 0.

```sh
zig build test --summary all
```
