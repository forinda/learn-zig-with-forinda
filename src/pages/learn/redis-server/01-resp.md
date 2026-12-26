---
title: "RESP"
description: "Check your understanding of RESP's commands and replies, inline commands, and parsing lengths from strangers."
group: "A Redis-compatible server"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-resp
competency: "I can implement a protocol that existing clients speak"
---

# RESP

**Read first:** [RESP](/projects/redis-server/01-resp) in Projects. This lesson checks you understood it.

## Recall

::: quiz How does redis-cli send `GET colour`?
- [ ] `GET colour\r\n`
- [x] `*2\r\n$3\r\nGET\r\n$6\r\ncolour\r\n`: an array of two bulk strings, each with its length first
- [ ] `+GET colour\r\n`
- [ ] `{"cmd":"GET","key":"colour"}`

Lengths first, so a value can hold any bytes, `\r\n` included.
:::

::: quiz Why does zedis read a bulk string in 64 KB pieces instead of allocating its whole length at once?
- [ ] Reads are faster in pieces
- [x] A client could announce 512 MB and send nothing; memory should grow only as the bytes really arrive
- [ ] Zig can't allocate more than 64 KB
- [ ] RESP sends strings in 64 KB pieces

Checking the length against a limit isn't enough on its own: the limit itself is large.
:::

::: quiz What does Redis 6.2 do with `*0\r\n`?
- [ ] Replies with an error
- [ ] Closes the connection
- [x] Nothing: an empty array is no command, and is ignored
- [ ] Replies with an empty array

Only the real server could tell you that, which is why the bytes were captured first.
:::

## Predict

A client sends these bytes, a PING followed by two bytes that aren't `\r\n`:

```text
*1\r\n$4\r\nPINGxx
```

::: quiz What does zedis reply?
- [x] +PONG
- [ ] -ERR Protocol error: expected '$', got 'x'
- [ ] Nothing: it waits for \r\n
- [ ] It closes the connection

Redis skips the two bytes after a bulk string without checking them, and so does zedis.
:::

## Fix it

```zig
const args = parser.next(arena.allocator()) catch |err| {
    ...
    return;
};
run(out, args) catch return;
```

```text
src/main.zig:65:18: error: expected type '[]const []const u8', found '?[]const []const u8'
src/main.zig:65:18: note: cannot convert optional to payload type
```

::: quiz What's missing, and what does it mean?
- [ ] A `try`
- [x] `orelse return`: next returns null when the client closed the connection between commands, and then there's nothing to run
- [ ] `.?`: there's always a command
- [ ] run should take an optional

A null here is a normal end, not an error.
:::

## Build it

### Exercise

Quotes in inline commands, as Redis has them: `SET "a b" 1` is three arguments, the middle one `a b`. A quote can
contain spaces; an unclosed quote is `-ERR Protocol error: unbalanced quotes in request`. Tests first.

```sh
zig build test --summary all
```
