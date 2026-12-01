---
title: "Commands"
description: "A command table looked up by name, Redis's arity rule, a store shared by every client behind one mutex, replies built before they're sent, numbers kept as text, Redis's exact error wording, and what redis-cli needs to start."
group: "A Redis-compatible server"
order: 2
step: 02-commands
---

# Commands

`zedis` can read a command. Now it has to do one: thirteen of Redis's, enough for `redis-cli` to feel at home,
with every reply byte for byte what Redis 6.2 sends.

## A table of commands

Each command is a name, how many arguments it takes, and a function:

<<< @/code/projects/redis/steps/02-commands/src/commands.zig#table

The **arity** is Redis's own convention, counting the command's name: `GET key` is exactly 2, so its arity is
`2`; `DEL key [key ...]` is at least 2, written `-2`. One rule then checks every command's argument count, and
gives Redis's error word for word:

<<< @/code/projects/redis/steps/02-commands/src/commands.zig#run

Finding a command walks the table: thirteen string comparisons at most. A hash map would be faster for hundreds of
commands; for thirteen, a loop over an array is simple and quick, and you can read the whole table at a glance.

## One store for everyone

The data is a hash map from key to value, and every client's task uses the same one:

<<< @/code/projects/redis/steps/02-commands/src/store.zig#store

Both keys and values are copies the store owns. The command's arguments live in a per-command arena that's reset
before the next command, so anything kept must be copied out:

<<< @/code/projects/redis/steps/02-commands/src/store.zig#set

### Why one lock for the whole command

`INCR visits` reads the number, adds one, and writes it back. Two clients doing that at the same moment, without a
lock: both read 41, both write 42, and a visit is lost. So `run` holds the store's mutex for the **whole
command**, and every command is **atomic**: it happens entirely before or entirely after any other. Redis gets the
same guarantee another way, by running every command on one thread.

### Never hold a lock while you wait for the network

A command's reply might be large (`MGET` of a thousand keys). If it were written straight to the client's
connection while the store was locked, a client on a slow network would hold the lock while its reply trickled
out, and every other client would wait. So the reply is built in memory first, the lock is released, and only then
is it sent:

```zig
reply.clearRetainingCapacity();
commands.run(io, store, &reply.writer, args) catch return;
out.writeAll(reply.written()) catch return; // the store is unlocked again: a slow client only waits for itself
out.flush() catch return;
```

It's the rule from [rooms and broadcasting](/guide/socket-io/62-rooms-and-broadcasting): hold a lock as briefly as
possible, and never across I/O someone else controls.

## Numbers are text

Redis has no separate number type. `INCR` reads a value as text, parses it, adds, and stores the new text. It's
strict about the text: Redis 6.2 refused `01`, `+5` and `-0` ("value is not an integer or out of range"),
though each is a number to `parseInt`. So `zedis` checks the form first:

<<< @/code/projects/redis/steps/02-commands/src/commands.zig#incr

The addition uses `@addWithOverflow`: adding one to the largest 64-bit number is an error reply, not a wrong
answer. Testing that edge found something in Redis itself:

```text
SET n 5
DECRBY n -9223372036854775808     ->  :-9223372036854775803  (Redis 6.2)
```

`DECRBY n x` computes `n - x` by negating `x`, and the smallest 64-bit number has no positive twin: negating it
overflows. In C, Redis 6.2's language, that's undefined behaviour, and the reply is a wrong number. Redis 7 added a
check (`ERR decrement would overflow`). In Zig, `-by` on that value panics in a safe build, so `zedis` had to
check first, and gives Redis 7's answer.

## KEYS and glob patterns

`KEYS pattern` lists the keys matching a **glob**: `*` for any run of characters, `?` for one. A recursive
matcher is a few lines:

<<< @/code/projects/redis/steps/02-commands/src/commands.zig#keys

(Real Redis also has `[abc]` classes and escapes. And `KEYS` walks every key while holding the lock, which on a
big database stalls every client; Redis's documentation warns against it in production and offers `SCAN`, which
walks in small steps.)

## What redis-cli needs

Started without a command, `redis-cli` first sends `COMMAND`, asking for the list of every command, for its
typing hints. Redis answered with 224 of them. `zedis` answers an empty list, `*0\r\n`, and `redis-cli` is
content: it just has no hints.

## Checked with redis-cli

```text
$ redis-cli -p 6380 SET colour blue
OK
$ redis-cli -p 6380 GET colour
blue
$ redis-cli -p 6380 INCR visits
1
$ redis-cli -p 6380 INCR colour
ERR value is not an integer or out of range
$ redis-cli -p 6380 MGET colour visits nothing
blue
1

$ redis-cli -p 6380 KEYS '*'
colour
visits
$ redis-cli -p 6380 DEL colour visits
2
```

The tests compare 28 replies with what Redis 6.2 sent for the same commands, byte for byte, and run two clients
over real connections, each seeing the other's writes.

::: tip Try it
Open two `redis-cli -p 6380` sessions. `SET` in one, `GET` in the other. Then `INCR` the same key from both.
:::

## In the project

`src/commands.zig` and `src/store.zig` are new; `main.zig` makes the store and builds each reply before sending
it. The project's files:

::: code-group
<<< @/code/projects/redis/steps/02-commands/src/commands.zig [commands.zig]
<<< @/code/projects/redis/steps/02-commands/src/store.zig [store.zig]
<<< @/code/projects/redis/steps/02-commands/src/main.zig [main.zig]
<<< @/code/projects/redis/steps/02-commands/build.zig [build.zig]
<<< @/code/projects/redis/steps/02-commands/build.zig.zon [build.zig.zon]
<<< @/code/projects/redis/steps/02-commands/src/resp.zig [resp.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/redis/diffs/02-commands.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/redis-server/02-commands) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
