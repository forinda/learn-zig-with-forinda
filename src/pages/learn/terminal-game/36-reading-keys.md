---
title: "Reading keys"
description: "Check your understanding of raw mode, reading without waiting, decoding keys, and restoring the terminal."
group: "A terminal game"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 36-raw-keys
competency: "I can read keys from the terminal as they are pressed"
---

# Reading keys

**Read first:** [Reading keys](/guide/terminal-game/36-reading-keys) in the Guide. This lesson checks you understood
it.

## Recall

::: quiz In raw mode with V.MIN and V.TIME at 0, what does a read return when no key has been pressed?
- [ ] It waits for the next key
- [x] At once, with 0 bytes
- [ ] error.WouldBlock
- [ ] The last key again

That's what lets a game loop ask for keys every frame and carry on either way.
:::

::: quiz Why does the decoder keep its state between reads, instead of decoding each read on its own?
- [ ] To remember which keys are held down
- [x] An arrow's three bytes can arrive in two reads (ESC [ now, A next time)
- [ ] To count key presses
- [ ] Terminals send every key twice

Decoded read by read, the second half of a split arrow would come out as the letter `A`.
:::

## Predict

```zig
var decoder: KeyDecoder = .{};
var keys: [8]Key = undefined;
const got = decoder.feed("a\x1b[Bb\x1b[", &keys);
```

::: quiz What is got?
- [ ] a, ESC, [, B, b, ESC, [
- [x] a, down, b
- [ ] a, down, b, escape
- [ ] a, b

`ESC [ B` is the down arrow. The last `ESC [` is the start of a sequence that hasn't finished: no key yet, the
decoder waits for the next read.
:::

## Fix it

```zig
const raw = keyboard.RawMode.enter(stdin);
defer raw.leave(stdin);
```

```text
src/main.zig:308:14: error: no field or member function named 'leave' in '@typeInfo(@typeInfo(@TypeOf(keys.RawMode.enter)).@"fn".return_type.?).error_union.error_set!keys.RawMode'
```

::: quiz What's the fix?
- [x] const raw = try keyboard.RawMode.enter(stdin);
- [ ] defer raw.?.leave(stdin);
- [ ] defer (raw catch unreachable).leave(stdin);
- [ ] errdefer raw.leave(stdin);

`enter` can fail (stdin may not be a terminal), so it returns an error union, and an error union has no `leave`.
`try` unwraps it. `catch unreachable` would crash the game whenever there's no terminal; `.?` is for optionals.
:::

## Build it

### Exercise

Show that the game is paused: while paused, write `paused: space to go on, q to leave` on the frame's last row, and
remove it when the race goes on. Keep `waitWithKeys` testable: split the "what does this key do?" part into
`fn onKey(key: Key, paused: *bool) ?Quit` (or similar) and test it with keys, no terminal needed: space flips
`paused`, `q` quits, an arrow does nothing.

```sh
zig build test --summary all
```
