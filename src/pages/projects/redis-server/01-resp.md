---
title: "RESP"
description: "What Redis is, the protocol its clients speak (RESP) byte by byte as redis-cli sends it, inline commands, parsing lengths a stranger sent without trusting them, and fuzzing a parser."
group: "A Redis-compatible server"
order: 1
step: 01-resp
---

# RESP

**Redis** is a database that keeps its data in memory and answers over the network: a program connects, sends
`SET colour blue`, and later anyone can send `GET colour` and get `blue` back. It's used as a cache in front of
slower databases, for sessions, counters and queues, and it's fast because almost everything it does is a hash map
lookup. Its clients exist for every language, and they all speak one protocol, **RESP** (REdis Serialization
Protocol).

This project builds `zedis`, a server that speaks RESP well enough that the real `redis-cli` and `redis-benchmark`
work against it unchanged. By the last step it keeps its data in [your key-value database](/projects/kv-database/05-a-library)
and is compared with Redis itself on the same machine. It builds on [Networking](/guide/networking/57-many-clients)
(a task per client) and [Socket.IO](/guide/socket-io/60-engine-io) (reading a protocol from the real thing).

<img class="lesson-art" src="/art/agama-redis.svg" alt="Agama, the course's lizard, beside a terminal and a stack of red cubes" width="400" height="300" />

## Watching the real thing

As in Part 12, the protocol was read from the wire before writing any code. `redis-cli` (Redis 6.2) talked to a real
Redis through a small proxy that logged every byte:

```text
client: *3\r\n$3\r\nSET\r\n$6\r\ncolour\r\n$4\r\nblue\r\n
server: +OK\r\n
client: *2\r\n$3\r\nGET\r\n$6\r\ncolour\r\n
server: $4\r\nblue\r\n
client: *2\r\n$3\r\nGET\r\n$7\r\nnothing\r\n
server: $-1\r\n
client: *2\r\n$4\r\nINCR\r\n$6\r\nvisits\r\n
server: :1\r\n
client: *2\r\n$3\r\nFOO\r\n$3\r\nbar\r\n
server: -ERR unknown command `FOO`, with args beginning with: `bar`, \r\n
```

(`\r\n` is the two bytes carriage return and line feed, which end every line in RESP.)

## A command: an array of bulk strings

A client sends every command as an **array** of **bulk strings**:

| Bytes | Means |
|---|---|
| `*3\r\n` | an array of 3 items follows |
| `$3\r\nSET\r\n` | a bulk string of 3 bytes: `SET` |
| `$6\r\ncolour\r\n` | 6 bytes: `colour` |
| `$4\r\nblue\r\n` | 4 bytes: `blue` |

Every string comes with its length first, so a value can hold any bytes at all, `\r\n` included: the reader takes
exactly that many and doesn't look inside. That's the same choice as [the key-value log's records](/projects/kv-database/01-a-log):
lengths, not separators, for data that can contain anything.

## Replies: five types

The first byte of a reply says what it is:

| First byte | Type | Example |
|---|---|---|
| `+` | simple string | `+OK\r\n` |
| `-` | error | `-ERR syntax error\r\n` |
| `:` | integer | `:1\r\n` |
| `$` | bulk string (`$-1` is nil: "no value") | `$4\r\nblue\r\n` |
| `*` | array of any of these | `*2\r\n$1\r\n1\r\n$-1\r\n` |

Writing them is one `print` each:

<<< @/code/projects/redis/steps/01-resp/src/resp.zig#replies

### Inline commands

RESP has a second way to send a command, for people typing into `telnet`: a plain line of words, `PING\r\n` or
`SET a 1\r\n`. A line that doesn't start with `*` is split on spaces. Real Redis also handles quotes in inline
commands (`SET "a b" 1`); `zedis` doesn't, and that's one of the exercises.

## Reading a command without trusting it

A server reads what strangers send. The lengths in a command are numbers someone else wrote, and a parser that
believes them can be made to do anything: `$9999999999\r\n` asks for 10 GB. Three rules, the same as for
[the key-value log](/projects/kv-database/03-crash-safety):

<<< @/code/projects/redis/steps/01-resp/src/resp.zig#limits

1. **Check every length against a limit before using it.** These are Redis's own limits; anything bigger is a
   protocol error, and the connection is closed.
2. **Don't allocate for a length until the bytes arrive.** Even 512 MB is too much to hand to anyone who asks:
   a client could announce 512 MB on a hundred connections and send nothing. So a bulk string is read in 64 KB
   pieces, growing as the data comes.
3. **Copy before reading more.** A line returned by the reader points into its buffer, which the next read reuses
   (the stale-slice bug from [WebSocket](/guide/networking/59-websocket)).

<<< @/code/projects/redis/steps/01-resp/src/resp.zig#next

<<< @/code/projects/redis/steps/01-resp/src/resp.zig#bulk

The errors match Redis's own, which were captured by sending it bad bytes:

```text
*1\r\n$-5\r\n       ->  -ERR Protocol error: invalid bulk length
*1\r\n:5\r\n        ->  -ERR Protocol error: expected '$', got ':'
*abc\r\n            ->  -ERR Protocol error: invalid multibulk length
*1\r\n$600000000   ->  -ERR Protocol error: invalid bulk length
*0\r\n and \r\n     ->  (nothing: ignored)
```

That last line was a surprise: an empty array, or an empty line, isn't an error to Redis, just nothing to do. Only
the real thing could tell you that, and `zedis` does the same.

### Fuzzing

A parser for untrusted input should be tried with input nobody would write. The test sends 20 000 inputs: half are
a real command with a few random bytes changed, half random noise. Each must give a command or a protocol error,
never a crash, a hang or a huge allocation:

<<< @/code/projects/redis/steps/01-resp/src/resp.zig#fuzz

In Debug, every out-of-bounds index or integer overflow in the parser would panic and fail the test. That's the
safety checks of [Part 13](/guide/shipping/64-measuring) doing a job here.

## The server

The server is Part 11's: listen on `127.0.0.1` only, a task per client:

<<< @/code/projects/redis/steps/01-resp/src/main.zig#serve

and each client reads a command, answers it, and flushes, until it leaves or sends something that isn't RESP:

<<< @/code/projects/redis/steps/01-resp/src/main.zig#client

Command names don't care about case (`ping` and `PING` are the same), so the comparison is `eqlIgnoreCase`:

<<< @/code/projects/redis/steps/01-resp/src/main.zig#run

## Checked with redis-cli

`zig build run -- --port 6380` (Redis's own port is 6379, so a real Redis can run alongside), then the real
client:

```text
$ redis-cli -p 6380 PING
PONG
$ redis-cli -p 6380 ECHO "hello world"
hello world
$ redis-cli -p 6380 ECHO
ERR wrong number of arguments for 'echo' command
$ redis-cli -p 6380 SET colour blue
ERR unknown command `SET`, with args beginning with: `colour`, `blue`,
```

Exactly what Redis says, down to the backquotes. `SET` is the next step.

::: tip Try it
No redis-cli? `telnet 127.0.0.1 6380` (or `nc`) and type `PING`: inline commands are for you. Then try
`*1` and `$4` by hand.
:::

## In the project

`src/resp.zig` reads commands and writes replies; `src/main.zig` is the server. The project's files:

::: code-group
<<< @/code/projects/redis/steps/01-resp/src/resp.zig [resp.zig]
<<< @/code/projects/redis/steps/01-resp/src/main.zig [main.zig]
<<< @/code/projects/redis/steps/01-resp/build.zig [build.zig]
<<< @/code/projects/redis/steps/01-resp/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/redis-server/01-resp) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
