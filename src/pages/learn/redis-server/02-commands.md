---
title: "Commands"
description: "Check your understanding of the command table, arity, the shared store's lock, and Redis's numbers as text."
group: "A Redis-compatible server"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 02-commands
competency: "I can implement a protocol that existing clients speak"
---

# Commands

**Read first:** [Commands](/projects/redis-server/02-commands) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does an arity of -2 mean?
- [ ] Exactly two arguments
- [x] At least two, counting the command's name: `DEL key [key ...]`
- [ ] At most two
- [ ] The command is deprecated

Redis's own convention, so one rule checks every command.
:::

::: quiz Why is the store's mutex held for a whole command, not just each read and write?
- [ ] Locking is cheaper that way
- [x] INCR reads and writes; two INCRs interleaved between those would both write the same number and lose a count
- [ ] Hash maps need it
- [ ] Redis requires it

A command that happens entirely before or after every other is atomic.
:::

::: quiz Why is each reply built in memory before it's sent?
- [x] So the lock is released before the network write: a slow client mustn't hold up the others
- [ ] Building in memory is faster
- [ ] RESP needs the length first
- [ ] To retry if the send fails

Never hold a lock across I/O someone else controls.
:::

## Predict

With `a` set and `b` not:

```text
EXISTS a a b
```

::: quiz What's the reply?
- [ ] :1
- [x] :2
- [ ] :3
- [ ] -ERR syntax error

A key named twice counts twice, as Redis 6.2 answered.
:::

## Fix it

```zig
const sum = @addWithOverflow(now, by);
```

```text
src/commands.zig:121:25: error: expected type 'i64', found 'struct { i64, u1 }'
```

::: quiz What's wrong?
- [ ] @addWithOverflow needs a type
- [x] It returns the sum and an overflow bit together; take both, `const sum, const overflow = ...`, and answer with an error when the bit is 1
- [ ] sum should be u1
- [ ] Use + instead

The overflow bit is the point: the largest number plus one is an error, not a wrong answer.
:::

## Build it

### Exercise

`APPEND key value` (adds to the end of a string, creating it if needed; replies with the new length) and
`STRLEN key` (0 for a missing key). Find their arity in Redis's documentation. Tests first, with replies from a real
Redis if you can run one.

```sh
zig build test --summary all
```
