---
title: "Persistence"
description: "How Redis keeps memory on disk (AOF and RDB), storing zedis's data in your own key-value database, encoding a value with its expiry, loading on startup, and appendfsync measured against Redis."
group: "A Redis-compatible server"
order: 4
step: 04-persistence
---

# Persistence

Stop `zedis` and everything is gone: the data lives in memory. Redis is the same until you ask it to keep a copy,
and it has two ways:

- **RDB**: every so often, write a snapshot of all the data to a file. Restarting loads the last snapshot, so
  anything since then is lost.
- **AOF** (append-only file): write every change to the end of a file as it happens, and replay the file on
  restart. Nothing is lost beyond what wasn't yet on the disk.

AOF is a log, appended to and replayed on start, which is exactly what [Project 1](/projects/kv-database/01-a-log)
built. So `zedis` keeps its data in your `kv`.

## kv as a package

`kv`'s step 05 is copied into `packages/kv/` and named in `build.zig.zon`, as Part 9 carried `bars`:

<<< @/code/projects/redis/steps/04-persistence/build.zig.zon#dependencies

Two small methods were added to the copy, the first things a second user of a library usually needs: walking every
key (to load them), and syncing on demand (for `everysec`, below):

<<< @/code/projects/redis/steps/04-persistence/packages/kv/src/db.zig#added

## Memory first, disk too

Every read is still a hash map lookup in memory: the disk is only for surviving restarts. Every **change** goes to
the disk first, then to memory, so if writing to the disk fails, the command fails and memory still matches what's
on disk:

```zig
if (s.disk) |disk| { // the disk first: if it fails, memory still matches it
    const bytes = try encode(s.gpa, value, expires_at);
    defer s.gpa.free(bytes);
    try disk.put(key, bytes);
}
try s.setInMemory(key, value, expires_at);
```

The client then gets an error reply (`-ERR DiskQuota`, say) and the server carries on.

### A value and its expiry, as bytes

`kv` stores bytes, so each value is written with its expiry in front of it:

<<< @/code/projects/redis/steps/04-persistence/src/store.zig#encoding

This is why the [last step](/projects/redis-server/03-expiring-keys) stored a moment rather than a duration. "Expires
at 18:02:31.250" means the same after a restart; "expires in 10 seconds" would mean 10 seconds from whenever the
server happened to start again.

## Loading on startup

On startup every key is read back from `kv` into memory. Keys whose moment passed while the server was down are
deleted from the disk instead:

<<< @/code/projects/redis/steps/04-persistence/src/store.zig#load

The keys to delete are collected first and deleted after the loop: deleting while walking `kv`'s index would
change the map being walked. Then, if most of the log is garbage, it's compacted before the server starts
listening, using [Project 1's compaction](/projects/kv-database/04-compaction):

<<< @/code/projects/redis/steps/04-persistence/src/main.zig#open

A restart, for real:

```text
$ redis-cli -p 6380 SET colour blue
$ redis-cli -p 6380 SET session abc EX 100
$ redis-cli -p 6380 SET token xyz PX 1500
$ redis-cli -p 6380 INCR visits
  (zedis stopped; two seconds later, started again)
zedis: 3 keys from zedis.kv (appendfsync everysec)
$ redis-cli -p 6380 GET colour
blue
$ redis-cli -p 6380 TTL session
95
$ redis-cli -p 6380 GET token

$ redis-cli -p 6380 GET visits
1
```

The token's 1.5 seconds ran out while the server was down, so it's gone; the session has its time left.

## appendfsync

[Crash safety](/projects/kv-database/03-crash-safety) measured what waiting for the disk costs. Redis lets you choose,
with a setting named `appendfsync`, and `zedis` takes the same choice on its command line:

<<< @/code/projects/redis/steps/04-persistence/src/main.zig#options

`everysec`, Redis's default, is a task:

<<< @/code/projects/redis/steps/04-persistence/src/main.zig#everysec

### Measured

`redis-benchmark` sends `SET` and `GET` from 50 clients at once. `zedis` (ReleaseFast) and Redis 6.2 with its AOF
on, on the same machine and disk:

| appendfsync | zedis SET/s | Redis 6.2 SET/s |
|---|---|---|
| `always` | 199 | 5 203 |
| `everysec` | 57 971 | 58 309 |
| `no` | 60 423 | |

With `everysec`, `zedis` keeps up with Redis. With `always`, Redis is **26 times faster**, on the same disk,
which can't be the disk. Each `zedis` `SET` waits for its own fsync, about 5 ms, one at a time under the store's
lock: 200 a second. Redis, with fifty clients waiting, must be covering many of them with each fsync. How, and how
`zedis` catches up, is the [next step](/projects/redis-server/05-pipelining).

::: tip Try it
Start `zedis`, set a few keys with and without `EX`, stop it with Ctrl+C, wait, and start it again.
:::

## In the project

`store.zig` writes through to `kv` and loads from it; `main.zig` opens it and has `--appendfsync` and
`--file`; `packages/kv` is Project 1's database. The project's files:

::: code-group
<<< @/code/projects/redis/steps/04-persistence/src/store.zig [store.zig]
<<< @/code/projects/redis/steps/04-persistence/src/main.zig [main.zig]
<<< @/code/projects/redis/steps/04-persistence/src/commands.zig [commands.zig]
<<< @/code/projects/redis/steps/04-persistence/build.zig [build.zig]
<<< @/code/projects/redis/steps/04-persistence/build.zig.zon [build.zig.zon]
<<< @/code/projects/redis/steps/04-persistence/src/resp.zig [resp.zig]
<<< @/code/projects/redis/steps/04-persistence/packages/kv/src/db.zig [packages/kv/src/db.zig]
<<< @/code/projects/redis/steps/04-persistence/packages/kv/src/kv.zig [packages/kv/src/kv.zig]
<<< @/code/projects/redis/steps/04-persistence/packages/kv/src/log.zig [packages/kv/src/log.zig]
<<< @/code/projects/redis/steps/04-persistence/packages/kv/build.zig [packages/kv/build.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/redis/diffs/04-persistence.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/redis-server/04-persistence) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
