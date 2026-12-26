---
title: "Expiring keys"
description: "Check your understanding of storing expiry as a moment, lazy and active expiry, and testable time."
group: "A Redis-compatible server"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 03-expiry
competency: "I can build a server that keeps state for many clients"
---

# Expiring keys

**Read first:** [Expiring keys](/projects/redis-server/03-expiring-keys) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does the store keep the moment a key expires rather than how long it has left?
- [ ] It uses less memory
- [x] Checking is one comparison with the clock, nothing has to count down, and a saved moment means the same after a restart
- [ ] Redis's protocol sends moments
- [ ] Durations can't be negative

TTL works it out when asked: the moment minus now.
:::

::: quiz If GET already deletes expired keys, why is there a sweep?
- [ ] GET is too slow
- [x] A key nobody reads again would otherwise stay in memory forever
- [ ] To make TTL accurate
- [ ] Redis requires two ways

Lazy expiry costs nothing for keys never read, and frees nothing either.
:::

::: quiz Why does every store operation take the time as an argument?
- [x] So tests can choose the moment instead of waiting for a real clock
- [ ] Reading the clock is expensive
- [ ] The clock isn't available in the store
- [ ] For thread safety

Time passed in is the easiest kind of time to test.
:::

## Predict

```text
SET k v PX 1500
(120 ms later)
TTL k
```

::: quiz What does TTL reply?
- [ ] :0
- [x] :1
- [ ] :2
- [ ] :1380

1380 ms left, rounded to the nearest second, as Redis does.
:::

## Fix it

```zig
for (args[1..]) |key| found += @intFromBool(c.store.get(key, c.now));
```

```text
src/commands.zig:102:36: error: expected 'bool', found 'optional'
```

::: quiz What's the fix?
- [ ] `@intFromBool(c.store.get(key, c.now).?)`
- [x] `@intFromBool(c.store.get(key, c.now) != null)`: get returns the value or null, and EXISTS asks which
- [ ] `@intFromPtr`
- [ ] Use `contains` on the map directly

Going through get also means an expired key counts as missing, as it must.
:::

## Build it

### Exercise

`SET key value NX` (only if the key doesn't exist, else reply nil) and `XX` (only if it does). They can be combined
with `EX` and `PX`, in any order. An expired key counts as not existing. Tests first, with the clock moved by hand.

```sh
zig build test --summary all
```
