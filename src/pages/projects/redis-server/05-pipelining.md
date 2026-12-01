---
title: "Pipelining"
description: "Round trips and pipelining, one flush for many replies, group commit across clients with a condition variable, the lock that stopped it working, and zedis measured against Redis 6.2."
group: "A Redis-compatible server"
order: 5
step: 05-pipelining
---

# Pipelining

Two things limit how many commands a server answers each second, and neither is the work the commands do. One is
**waiting for the network**: a client sends a command and waits for the reply before sending the next. The other,
with `appendfsync always`, is **waiting for the disk**. This step does less of both, by doing things together.

## Round trips

Even on one computer, sending a command and getting the reply back takes a while: the client writes, the operating
system wakes the server, the server answers, and the client is woken in turn. A client that waits for each reply
spends most of its time waiting. **Pipelining** means sending many commands without waiting, and reading all the
replies afterwards. RESP allows it with no change at all: commands are just bytes, one after another.

The server's side is to notice a pipeline and answer it in one go. If more commands are already in the read buffer
after answering one, answer them too before sending anything:

<<< @/code/projects/redis/steps/05-pipelining/src/main.zig#pipeline

One flush (one write to the network) for a whole pipeline's replies. A test sends 1000 `INCR`s in a single write
and checks that 1000 replies come back in order, followed by a 100 KB value, bigger than the 16 KB write buffer, which
goes out in pieces as the buffer fills:

<<< @/code/projects/redis/steps/05-pipelining/src/main.zig#test-pipeline

## Group commit, across clients

The [last step](/projects/redis-server/04-persistence) left a puzzle: with `appendfsync always`, Redis answered 5 203
`SET`s a second and `zedis` 199, on the same disk. One fsync takes about 5 ms, so one fsync per `SET` can't go
faster than 200 a second. Redis must be covering several `SET`s with each fsync. It does: Redis serves all its
clients from one loop, and once per pass through the loop it writes everything that pass changed and fsyncs once,
before sending any of those replies. That's [group commit](/projects/kv-database/03-crash-safety), across clients.

`zedis` has a task per client instead of one loop, so group commit needs the tasks to meet. One task does the
fsyncs; each client, after writing, registers and waits until an fsync that started after its write has finished:

<<< @/code/projects/redis/steps/05-pipelining/src/commit.zig#committer

<<< @/code/projects/redis/steps/05-pipelining/src/commit.zig#wait

<<< @/code/projects/redis/steps/05-pipelining/src/commit.zig#run

A **condition variable** (`Io.Condition`) is how a task waits for something another task will make true. `wait`
releases the mutex and sleeps until signalled, then takes the mutex back; the `while` around it checks again,
because being woken isn't proof (another client's fsync may have finished, not yours). The syncing task takes the
count, fsyncs **with the mutex free** so more clients can register meanwhile, then wakes everyone. Whoever registered
during that fsync is covered by the next one, all together.

`Committer` is a type function, `Committer(Disk)` as in [Part 12](/guide/socket-io/61-socket-io-packets): the
server makes `Committer(kv.Db)`, and the test makes one with a fake disk whose fsync takes 20 ms and counts itself,
so it can check that 20 waiting clients needed fewer than 20 fsyncs.

### It didn't work

The first measurement after writing this:

```text
SET: 180.56 requests per second, p50=234.751 msec
```

No better. Rather than guess, the committer printed each round:

```text
sync round: target 1 (synced 0)
sync round: target 4 (synced 1)
sync round: target 5 (synced 4)
sync round: target 6 (synced 5)
```

One write per fsync: nothing was being grouped. Clients weren't getting to register during an fsync, so something
was stopping them from writing at all. It was `kv`: its `sync` held the database's mutex for the whole fsync, and
every `put` needs that mutex. While one fsync ran, every `SET` waited at the lock; when it finished, one `SET` got
through, registered, and started the next fsync, alone.

An fsync doesn't need the lock: it makes whatever has been written so far durable, and writes during it are fine
(the next fsync covers them). So `sync` now holds the mutex only to read which file:

<<< @/code/projects/redis/steps/05-pipelining/packages/kv/src/db.zig#added

and the rounds became:

```text
sync round: target 500 (synced 455)
sync round: target 505 (synced 500)
sync round: target 550 (synced 505)
```

about 25 writes per fsync. The lesson is [Part 13](/guide/shipping/64-measuring)'s: the measurement said the change
didn't help, and printing what the code actually did found why in one run. A lock held across slow I/O had turned
fifty tasks back into one.

## zedis against Redis

`redis-benchmark` with 50 clients, `zedis` in ReleaseFast and Redis 6.2 with its AOF on, both on this machine
(Ryzen 5 5600G, ext4):

| | zedis | Redis 6.2 |
|---|---|---|
| `SET`, appendfsync always | 4 816/s | 5 203/s |
| `SET`, appendfsync everysec | 61 538/s | 58 651/s |
| `GET` | 72 993/s | 58 824/s |
| `SET`, pipelined 16 at a time | 166 806/s | 628 931/s |
| `GET`, pipelined 16 at a time | 930 233/s | 746 269/s |

Group commit brought `always` from 199 to 4 816 a second, close to Redis. Without pipelining, both are limited by
round trips, and `zedis` keeps up. Pipelining multiplies both, and `zedis` is ahead on `GET`: reading and parsing
each client's commands happens on many cores at once (the commands themselves still take turns under the store's
lock), where Redis 6.2 does everything on one thread by default. Pipelined `SET` is where Redis wins
clearly, almost four times over: Redis gathers a whole loop's changes into one write to its AOF, while `zedis` makes
one `kv` write (a system call) per `SET`, each under the store's lock. Batching a pipeline's writes into one, with `kv`'s own
`putMany`, is this step's exercise.

## What Redis adds

| Feature | What it's for |
|---|---|
| more **data types**: lists, hashes, sets, sorted sets, streams | queues, leaderboards (a sorted set is one command), counting unique things |
| **pub/sub** | messages to whoever is listening right now |
| **replication** | copies on other machines, for reading from and for taking over |
| **Redis Cluster** | data split across machines by key |
| **Lua scripts** and transactions (`MULTI`) | several commands as one, on the server |
| RDB snapshots, AOF rewriting in the background | fast restarts, logs that don't grow forever |
| memory limits and eviction (LRU, LFU) | a cache that stays within its memory |

Every one of them is built on what you now have: a protocol parser that trusts nothing, a table of commands, shared
state behind a lock, time as a value, a log on disk, and measuring against the real thing.

::: tip Try it
`redis-benchmark -p 6380 -t set,get -q`, then add `-P 16`, then `-P 64`. Where does it stop getting faster?
:::

## In the project

`src/commit.zig` is new; `main.zig` answers pipelines and waits for the committer; `store.zig` counts writes;
`packages/kv`'s `sync` no longer holds the lock. The project's files:

::: code-group
<<< @/code/projects/redis/steps/05-pipelining/src/commit.zig [commit.zig]
<<< @/code/projects/redis/steps/05-pipelining/src/main.zig [main.zig]
<<< @/code/projects/redis/steps/05-pipelining/src/store.zig [store.zig]
<<< @/code/projects/redis/steps/05-pipelining/src/commands.zig [commands.zig]
<<< @/code/projects/redis/steps/05-pipelining/build.zig [build.zig]
<<< @/code/projects/redis/steps/05-pipelining/build.zig.zon [build.zig.zon]
<<< @/code/projects/redis/steps/05-pipelining/src/resp.zig [resp.zig]
<<< @/code/projects/redis/steps/05-pipelining/packages/kv/src/db.zig [packages/kv/src/db.zig]
<<< @/code/projects/redis/steps/05-pipelining/packages/kv/src/kv.zig [packages/kv/src/kv.zig]
<<< @/code/projects/redis/steps/05-pipelining/packages/kv/src/log.zig [packages/kv/src/log.zig]
<<< @/code/projects/redis/steps/05-pipelining/packages/kv/build.zig [packages/kv/build.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/redis/diffs/05-pipelining.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/redis-server/05-pipelining) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
