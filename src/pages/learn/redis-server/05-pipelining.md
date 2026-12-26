---
title: "Pipelining"
description: "Check your understanding of round trips, pipelining, group commit with a condition variable, and the lock that stopped it."
group: "A Redis-compatible server"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-pipelining
competency: "I can build a server that keeps state for many clients"
---

# Pipelining

**Read first:** [Pipelining](/projects/redis-server/05-pipelining) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does the server do differently for a pipeline?
- [ ] It runs the commands at the same time
- [x] While more commands are already in its read buffer it answers them before flushing, so many replies go out in one write
- [ ] It needs a special command to start one
- [ ] It sorts the commands

RESP needs no change for pipelining: commands are just bytes in a row.
:::

::: quiz Why does waitForDisk loop `while (c.synced < mine)` around wait?
- [ ] wait might return early on error
- [x] Being woken isn't proof: the fsync that finished may have started before this client registered
- [ ] To spin while the disk works
- [ ] Conditions can't be used without a loop in Zig

Wake, check, sleep again if it's not yours yet.
:::

::: quiz Why did group commit at first make no difference?
- [ ] The committer had a bug in its counting
- [x] kv's sync held the database's mutex during the fsync, so no client could write (and register) until it finished
- [ ] The disk was too fast
- [ ] redis-benchmark doesn't pipeline

A lock held across slow I/O turned fifty tasks back into one.
:::

## Predict

One write from a client:

```text
INCR n\r\nINCR n\r\nGET n\r\n
```

::: quiz What comes back, in one write?
- [ ] :2\r\n
- [x] :1\r\n:2\r\n$1\r\n2\r\n
- [ ] :1\r\n only: one command per read
- [ ] $1\r\n2\r\n:1\r\n:2\r\n

Every reply, in order, flushed once.
:::

## Fix it

`Committer.run` written with `disk: anytype`, started with `io.concurrent(Committer.run, .{ &committer, io, &disk })`:

```text
<zig>/lib/std/meta.zig:773:35: error: cannot create ArgsTuple for function with an 'anytype' parameter
```

::: quiz Why, and what's the fix?
- [ ] concurrent can't take methods
- [x] concurrent needs the function's argument types to make a tuple, and anytype has none; make Committer a type function, `Committer(Disk)`, so `run` takes `*Disk`
- [ ] Use async instead
- [ ] Pass the disk as a global

A type function fixes the type before anything needs to know it.
:::

## Build it

### Exercise

Batch a pipeline's writes: while answering a pipeline, collect its changes and write them to kv with one
`putMany` before flushing, instead of one `put` per SET. Measure `redis-benchmark -t set -P 16` before and after.
Watch out: a GET later in the same pipeline must see an earlier SET.

```sh
zig build test --summary all
```

## Stretch

Two ways on:

- **Lists.** `LPUSH`, `RPUSH`, `LPOP`, `LRANGE`: a second value type, which means a `WRONGTYPE` error when a
  command meets the other kind (`-WRONGTYPE Operation against a key holding the wrong kind of value`), and an
  encoding on disk that says which type a value is.
- **Back to Tour.** `PUBLISH` and `SUBSCRIBE`: the board from Part 12 publishes each race tick to a channel, and
  `redis-cli -p 6380 SUBSCRIBE race:7` prints them as they happen.
