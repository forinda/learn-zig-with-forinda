# Project 2: A Redis-Compatible Server Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The second project. Learners build `zedis`, a server that speaks Redis's protocol (RESP) well enough that
the real `redis-cli` and `redis-benchmark` work against it unchanged: strings, counters, expiring keys, many clients,
pipelining, and data kept on disk in the key-value database they built in Project 1.

**Architecture:** Site: a second project group "A Redis-compatible server" (slug `redis-server`, code folder
`code/projects/redis/`). Pages `src/pages/projects/redis-server/01-..05-*.md`, lessons in the Course. Each step is a
complete program; from step 04 it carries Project 1's `kv` (step 05) as a path package in `packages/kv/`, as Part 9
carried `bars`. Networking reuses Part 11's patterns: `std.Io.net`, one task per client in a `Group`, a `Mutex` on
shared state.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("the first projects after the parts").

## Global Constraints

- Zig 0.17.0; CI on three systems uses a hand-written RESP test client (no Redis in CI); the real `redis-cli` and
  `redis-benchmark` (Redis 6.2, the version in Felix's dev-docker, run as a throwaway `redis:6.2` container, never his
  `redis` service or its volume) are the local check, recorded on the pages.
- Error replies match Redis's wording byte for byte where the page quotes them.
- Zig blocks ≤ 15 lines; no AI attribution; small code (the server a few hundred lines).

## Verified facts (planning probe: redis-cli 6.2 through a logging proxy to redis:6.2)

```text
client: *3\r\n$3\r\nSET\r\n$6\r\ncolour\r\n$4\r\nblue\r\n          server: +OK\r\n
client: *2\r\n$3\r\nGET\r\n$6\r\ncolour\r\n                         server: $4\r\nblue\r\n
client: *2\r\n$3\r\nGET\r\n$7\r\nnothing\r\n                        server: $-1\r\n
client: *2\r\n$4\r\nINCR\r\n$6\r\nvisits\r\n                        server: :1\r\n
client: *2\r\n$4\r\nINCR\r\n$6\r\ncolour\r\n                        server: -ERR value is not an integer or out of range\r\n
client: *2\r\n$3\r\nFOO\r\n$3\r\nbar\r\n                            server: -ERR unknown command `FOO`, with args beginning with: `bar`, \r\n
client: *1\r\n$3\r\nGET\r\n                                         server: -ERR wrong number of arguments for 'get' command\r\n
inline: PING\r\nSET a 1\r\nGET a\r\n                                server: +PONG\r\n+OK\r\n$1\r\n1\r\n
```

- Interactive (or piped) `redis-cli` sends `*1\r\n$7\r\nCOMMAND\r\n` first, for its command hints; one-shot
  `redis-cli SET ...` doesn't.
- `redis-benchmark -t set,get -n 100000 -q` against redis:6.2 (Docker port forward): SET 61 087, GET 61 012
  requests/s; with `-P 16` (pipelining): SET 763 358, GET 806 451.

## Review Focus

1. Malformed input (a bulk length of -2 or 10^12, a missing `\r\n`, an array of 0, bytes after the last command, a
   client that sends half a command and waits): an error reply or a closed connection for that client, never a crash
   or a huge allocation; seeded fuzzing over the parser.
2. A client disconnecting mid-command, or many at once: the server and other clients carry on.
3. An expired key is never returned, by GET, EXISTS, TTL or INCR, even if the sweep hasn't reached it yet.
4. Restart: every key and its expiry time is back; a key that expired while the server was down is gone.
5. Pipelined commands are answered in order, all of them, even when the replies don't fit one write.

---

### Task 1: Site entries

`src/course.ts` projects: `{ slug: 'redis-server', code: 'redis', title: 'A Redis-compatible server', buildsOn:
['networking', 'socket-io', 'memory'], competencies: ['I can implement a protocol that existing clients speak', 'I can
build a server that keeps state for many clients'] }`; `src/groups.ts` group; home page and README entry.

### Task 2: Code steps 01–05 (`code/projects/redis/steps/`)

- **01-resp** — `resp.zig`: parse a command (an array of bulk strings, or an inline line), with limits (bulk ≤ 512 MB
  as Redis, array ≤ 1M items, a line ≤ 64 KB) checked before allocating; write simple strings, errors, integers, bulk
  strings, null, arrays. `main.zig`: `zedis --port 6380`, one task per client, `PING` and `ECHO`. Tests: the captured
  bytes parse; replies encode to the captured bytes; inline commands; seeded fuzzing.
- **02-commands** — `store.zig`: a `StringHashMap` behind a `Mutex`; `SET`, `GET`, `DEL`, `EXISTS`, `INCR`/`DECR`/
  `INCRBY`, `MGET`, `KEYS *` (all only), `COMMAND` (an empty array, enough for redis-cli); errors in Redis's words.
  Tests: each command against the captured replies, through a Zig test client over TCP; two clients see each other's
  writes. Real `redis-cli` session recorded.
- **03-expiry** — `SET ... EX/PX`, `EXPIRE`, `PEXPIRE`, `TTL`, `PTTL`, `PERSIST`; lazy expiry on every read, plus a
  sweep task (Redis's way: sample 20 keys with an expiry, delete the expired, repeat while over 25% were expired),
  the clock passed in so tests control time. Tests: expired keys never returned; the sweep frees memory without reads.
- **04-persistence** — `packages/kv` (Project 1 step 05, plus `Db.sync()`); every write goes to kv (value encoding: an
  8-byte expiry time, 0 for none, then the value); startup loads it, dropping keys that expired while down;
  `--appendfsync always|everysec|no` (everysec: a task that syncs once a second). Tests: restart keeps keys and TTLs;
  expired-while-down are gone. Page measures each fsync mode with `redis-benchmark`.
- **05-pipelining** — read every command already in the buffer before flushing replies (one write per batch), a
  per-client output buffer limit; `redis-benchmark` with and without `-P 16` against zedis and against Redis 6.2 on
  the same machine; `INFO` with a few fields. Tests: 1000 pipelined commands answered in order; replies larger than
  the write buffer.

### Task 3: Project pages 01–05

`01-resp.md` (what Redis is, RESP's types byte by byte, inline commands, parsing untrusted lengths, the captures),
`02-commands.md` (a command table dispatched by name, the store, Redis's error wording, many clients and one mutex,
COMMAND and what redis-cli needs), `03-expiring-keys.md` (time in a server, lazy vs active expiry, Redis's sampling
sweep, testable clocks), `04-persistence.md` (Redis's AOF and RDB, storing in your own kv, encoding expiry,
appendfsync, measured), `05-pipelining.md` (round trips, pipelining, output buffers, benchmarks against real Redis,
what Redis adds: data types, replication, cluster, Lua).

### Task 4: Lessons 01–05

Competencies as Task 1: 01–02 the protocol one, 03–05 the state one. Exercises: 01 `ECHO` with no arguments' exact
error; 02 `APPEND` and `STRLEN`; 03 `SET ... NX`; 04 `FLUSHALL`; 05 `LPUSH`/`LRANGE` lists. Stretch (05): the Tour
board publishes race ticks with `PUBLISH`/`SUBSCRIBE`, watched with `redis-cli SUBSCRIBE`.

### Task 5: Art

`public/art/agama-redis.svg`: Agama at a terminal with a red cube (Redis's colour, not its logo).

### Task 6: Check and PR

All checks on three systems; the real `redis-cli` and `redis-benchmark` runs recorded; self-review against the
Review Focus; PR with rulings.
