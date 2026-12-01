---
title: "Expiring keys"
description: "Keys with a lifetime: SET EX and EXPIRE, storing a moment instead of a duration, deleting lazily on read, Redis's random sampling sweep, and a clock the tests control."
group: "A Redis-compatible server"
order: 3
step: 03-expiry
---

# Expiring keys

Much of what goes into Redis is meant to disappear: a login session that lasts an hour, a cached page good for five
minutes, a rate limit that resets every second. So any key can have a **time to live**:

```text
$ redis-cli -p 6380 SET colour blue EX 10
OK
$ redis-cli -p 6380 TTL colour
10
$ redis-cli -p 6380 PTTL colour
8966
$ redis-cli -p 6380 PERSIST colour
1
$ redis-cli -p 6380 TTL colour
-1
```

`EX` is seconds, `PX` milliseconds; `EXPIRE` and `PEXPIRE` give an existing key a lifetime, `PERSIST` takes it
away, and `TTL` answers `-1` for a key that never expires and `-2` for no key at all. Every reply on this page
was checked against Redis 6.2, as before.

## A moment, not a duration

The store keeps, for each key that expires, **when**: a timestamp in milliseconds since 1970. Not "10 seconds",
which would have to count down, but "at 18:02:31.250". Checking a key is one comparison with the clock, and
(next step) the moment can be saved to disk and still mean the same after a restart.

<<< @/code/projects/redis/steps/03-expiry/src/store.zig#store

The expiry times live in a second map whose keys are the main map's own keys (no copies), and only keys that expire
are in it. It's an **array** hash map, which keeps its entries in an array as well; the sweep below needs that, to
pick entries at random.

`SET` takes the options:

<<< @/code/projects/redis/steps/03-expiry/src/commands.zig#set

`+|` is **saturating addition** (it stops at the largest `i64` instead of overflowing), and `EX 0` is refused with
Redis's `invalid expire time in set`. One detail the real Redis showed: `SET` clears an expiry, but `INCR` keeps
it. Counting the visits in a session doesn't make the session last longer. So the store has `replace`, which
changes a value and keeps its time.

## Deleting: when asked, and in the background

When exactly does an expired key get deleted? Two answers, and Redis uses both.

### When someone asks: lazily

Every read goes through `get`, and `get` checks the time first:

<<< @/code/projects/redis/steps/03-expiry/src/store.zig#get

So an expired key is **never returned**: not by `GET`, `EXISTS`, `TTL` or `INCR`, whatever else has or hasn't
happened. It costs one comparison per read, and nothing at all for keys nobody reads.

### Nobody asks: the sweep

But a key nobody reads again would stay in memory forever: a million expired sessions, never touched, filling the
server. So a task wakes ten times a second and looks for them. Looking at every key each time would take as long as
the database is big. Redis does something cleverer: it picks **20 keys at random** from those with an expiry,
deletes the expired ones, and if more than a quarter were expired, it goes again.

<<< @/code/projects/redis/steps/03-expiry/src/store.zig#sweep

It's a statistical bet. If fewer than a quarter of the sampled keys were expired, probably fewer than about a
quarter of all of them are, and that's allowed to wait. If many have expired at once, it keeps going, at most 16
rounds a tick so one sweep never holds the lock for long. The task itself is a loop:

<<< @/code/projects/redis/steps/03-expiry/src/main.zig#sweep

Watching it: 10 000 keys that expire after half a second, loaded with `redis-cli --pipe`, then nothing but
`DBSIZE` (how many keys there are, counting expired ones not yet deleted, as Redis does):

```text
DBSIZE at +0s: 9681
DBSIZE at +1s: 4881
DBSIZE at +2s: 81
```

Nobody read a single key. The sweep deleted them, at most 320 a tick, and a couple of seconds later they were gone.

## A clock the tests control

A test that waits ten real seconds for a key to expire is slow, and a test that waits 100 ms is flaky on a busy
machine. So nothing in the store reads the clock. Every operation takes the time as an argument (`get(key, now)`),
the server passes the real clock, and the tests pass whatever moment they like:

<<< @/code/projects/redis/steps/03-expiry/src/store.zig#test-sweep

The test of every expiry reply runs the commands at chosen moments, `TTL` at 240 ms after `SET ... EX 10`, and
expects Redis's exact answers, `:10` and `:9760`. Time passed in is the easiest kind of time to test.

::: tip Try it
`SET token abc PX 300`, then `GET token` as fast as you can type it, twice.
:::

## In the project

`store.zig` keeps expiry times and sweeps; `commands.zig` has `EXPIRE`, `PEXPIRE`, `TTL`, `PTTL`, `PERSIST`
and `DBSIZE`; `main.zig` runs the sweep. The project's files:

::: code-group
<<< @/code/projects/redis/steps/03-expiry/src/store.zig [store.zig]
<<< @/code/projects/redis/steps/03-expiry/src/commands.zig [commands.zig]
<<< @/code/projects/redis/steps/03-expiry/src/main.zig [main.zig]
<<< @/code/projects/redis/steps/03-expiry/build.zig [build.zig]
<<< @/code/projects/redis/steps/03-expiry/build.zig.zon [build.zig.zon]
<<< @/code/projects/redis/steps/03-expiry/src/resp.zig [resp.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/redis/diffs/03-expiry.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/redis-server/03-expiring-keys) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
