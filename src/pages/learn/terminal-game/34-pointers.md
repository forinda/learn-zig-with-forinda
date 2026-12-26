---
title: "Pointers"
description: "Check your understanding of the kinds of pointer, const, slices as pointers, and [*]T."
group: "A terminal game"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 34-pointers
competency: "I can split a program into files and pass pointers between them"
---

# Pointers

**Read first:** [Pointers](/guide/terminal-game/34-pointers) in the Guide. This lesson checks you understood it.

## Recall

::: quiz How big is a []u8 on a 64-bit machine, whatever its length?
- [ ] 8 bytes
- [x] 16 bytes: an address and a length
- [ ] Its length in bytes
- [ ] 1 byte per item, plus 8

A slice is a pointer and a length. That's why passing one never copies the items.
:::

::: quiz const p: *u32 = &speed; What can you do with p?
- [x] Change speed through it (p.* = 5), but not make p point elsewhere
- [ ] Neither change speed nor make p point elsewhere
- [ ] Make p point elsewhere, but not change speed
- [ ] Both

`const` on the variable fixes where it points; the `*u32` (not `*const u32`) lets you change what's there.
:::

## Predict

```zig
var road = [_]u8{ 'a', 'b', 'c', 'd' };
const whole: *[4]u8 = &road;
const slice: []u8 = whole;
const many: [*]u8 = slice.ptr;
many[1] = 'B';
std.debug.print("{s} {d} {d} {c}\n", .{ &road, whole.len, slice.len, (many + 2)[0] });
```

::: quiz What does it print?
- [ ] abcd 4 4 c
- [x] aBcd 4 4 c
- [ ] aBcd 4 4 B
- [ ] It doesn't compile: [*]u8 has no length

All three point at the same four bytes, so writing through `many` changes `road`. `many + 2` is the address two
bytes on (allowed on `[*]T`), where `c` is. `many` has no `.len`, but nothing here asks for it.
:::

## Fix it

```zig
const speed: u32 = 10;
const p: *u32 = &speed;
```

```text
e3.zig:3:21: error: expected type '*u32', found '*const u32'
e3.zig:3:21: note: cast discards const qualifier
```

::: quiz What's the fix, if p only needs to read speed?
- [x] const p: *const u32 = &speed;
- [ ] const p: *u32 = @constCast(&speed);
- [ ] var p: *u32 = &speed;
- [ ] const p: []u32 = &speed;

`&` of a `const` is a `*const`: there's nothing to change. `@constCast` compiles, and then a write through it changes
a value that was promised never to change. Making `p` a `var` changes where `p` may point, not what it may change.
:::

## Build it

### Exercise

Add `pub fn fill(self: *const Screen, x: usize, y: usize, w: usize, h: usize, byte: u8) void` to `Screen`: fill a
rectangle, cut off at the screen's edges (a rectangle half off the screen fills the half that's on it). Use `row`
and slicing, not `at` in a double loop. Tests first: a 2×2 rectangle in a 4×3 screen; one that runs off the right
edge; one entirely off the screen changes nothing.

```sh
zig build test --summary all
```
