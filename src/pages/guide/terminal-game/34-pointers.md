---
title: "Pointers"
description: "Every kind of pointer side by side: *T, *const T, *[N]T, []T, [*]T, sentinels and ?*T; & and .* as one idea; a const pointer versus a pointer to const; why *T has no arithmetic; and how slices are pointers."
group: "A terminal game"
order: 2
step: 34-pointers
---

# Pointers

The game has used pointers since Part 2: `|*rider|` to change riders in a loop, `self: *Race` to step a race,
`?*Rider` for a rider who might not exist, slices everywhere. Each time, the page explained just enough for that
spot. Now the game is about to draw frames, a screen of characters in memory that several functions write into, and
it's time to see every kind of pointer in one place, how they relate, and which one to reach for.

## An address, and what's there

A **pointer** is the address of a value: where it lives in memory. `&` gives you a value's address; `.*` gives you
back the value at an address. They're two halves of one idea:

```zig
var speed: u32 = 10;
const p: *u32 = &speed; // p: where speed lives
p.* += 1;               // change what's there
```

```text
11 11 11
```

(`speed`, `p.*` and a read-only pointer to it all read 11: there's one `u32`, and three ways to reach it.)

A pointer is the size of an address, 8 bytes on a 64-bit machine, whatever it points at. Passing a pointer to a
big struct copies 8 bytes, not the struct: that's why `Race`'s methods take `self: *Race` or `*const Race`.

## The kinds of pointer

| Type | Points at | Knows its length | Can be null | Index | In the game |
|---|---|---|---|---|---|
| `*T` | one `T` | (one) | no | `p.*` | `self: *Race`, `screen.at(x, y)` |
| `*const T` | one `T`, read-only | (one) | no | `p.*` | `self: *const Race` |
| `*[N]T` | an array of exactly `N` | yes, in the type | no | `p[i]` | `&road` before it becomes a slice |
| `[]T` | a run of `T`s | yes, `.len` | no | `s[i]`, checked | rows of the screen, every list |
| `[*]T` | a run of `T`s, length unknown | no | no | `p[i]`, **not checked** | C libraries (Part 11) |
| `[:0]T`, `[*:0]T` | a run that ends with a 0 | yes / by the 0 | no | | string literals, C strings |
| `?*T` | one `T`, or nothing | | yes | `if (p) \|q\|` | `riderNamed` |

They turn into each other in the safe direction, without a cast:

```zig
var road = [_]u8{ 'a', 'b', 'c', 'd' };
const whole: *[4]u8 = &road;      // the whole array: its length is in the type
const slice: []u8 = whole;        // a pointer and a length
const many: [*]u8 = slice.ptr;    // just the address: the length is gone
many[1] = 'B';
```

```text
aBcd 4 4 c
```

Going the other way (a `[*]u8` to a slice) needs the length from somewhere else: `many[0..4]`.

### Slices are pointers

A slice is exactly two things: a pointer and a length.

```text
sizes: *u8 8, ?*u8 8, []u8 16, [*]u8 8
```

16 bytes: the 8-byte address and an 8-byte length. That's why passing a slice never copies the items, why
`std.mem.eql` is needed to compare what two slices hold, and why a slice into a list goes stale when the list
moves ([Lists that grow](/guide/memory/19-lists-that-grow)).

### [*]T: no length, no checks

With no length, nothing can check an index. A slice past its end stops the program; a many-item pointer reads
whatever is there:

```text
many[6]: 0 (no check)
thread 1882673 panic: index out of bounds: index 6, len 4
```

`[*]T` exists for talking to C, which passes addresses without lengths. In Zig code, use slices.

### Sentinels: a run that ends with a 0

`[:0]u8` is a slice with a guaranteed `0` after its last item: C's way of marking where text ends. A string literal
is one:

```text
4 0 *const [4:0]u8
```

`"Heap"` is a pointer to 4 bytes plus a 0: `.len` is 4, and `name[4]` is the 0. It turns into a `[]const u8` when
you need one, and into a C string (`[*:0]const u8`) for Part 11.

## const on the pointer, or on what it points at

Two different promises:

```zig
const p: *u32 = &speed;       // p always points at speed; speed can change through p
var r: *const u32 = &speed;   // r can point elsewhere; nothing can change through r
```

Changing through a `*const`:

```text
e1.zig:4:6: error: cannot assign to constant
```

Pointing a `const` pointer somewhere else:

```text
e4.zig:4:5: error: cannot assign to constant
```

And taking a mutable pointer to a `const` value:

```text
e3.zig:3:21: error: expected type '*u32', found '*const u32'
e3.zig:3:21: note: cast discards const qualifier
```

`&` of a `const` gives a `*const`. A function that only reads should take `*const T` (or a value): callers can pass
it anything, and it promises not to change what it's given.

## No arithmetic on *T

In C, a pointer plus one is the next thing in memory, whether or not anything's there. Zig doesn't allow it on a
single-item pointer:

```text
e2.zig:4:20: error: incompatible types: '*u32' and 'comptime_int'
```

A `*u32` points at one `u32`; "the next one" doesn't exist as far as the type knows. When there really is a run of
them, say so with a slice and use an index, which is checked; `[*]T` allows `many + 2` for the C cases.

## Alignment, in one paragraph

Values sit at addresses that are a multiple of their **alignment**: a `u32` at a multiple of 4, a `u8` anywhere
(`@alignOf(u32)` is 4, `@alignOf(u8)` is 1). Pointer types carry it (`*align(4) u32`, usually left implicit), so a
`*u8` into a byte buffer can't be turned into a `*u32` without `@alignCast` checking the address. You'll meet it
when reading binary files (Part 9) and in C code (Part 11).

## Back from a field to its struct

`@fieldParentPtr` (from [Queues](/guide/data-structures/23-queues-and-priority-queues)) is the one pointer trick
that goes the other way: from a pointer to a struct's field, back to the struct, by subtracting where the field
sits inside it. It's how an intrusive linked list's `node` finds its rider.

::: tip Try it
Make `var road = [_]u8{ 'a', 'b', 'c', 'd' };`, take `const second: *u8 = &road[1];` and set `second.* = 'X'`.
Print `road`. Then take `const rest = road[1..];` and print its type with `@typeName(@TypeOf(rest))`. Is it a
slice or a pointer to an array?
:::

## Which pointer when

| You need | Use | Because |
|---|---|---|
| a function to change one value of the caller's | `*T` | the address, nothing copied |
| a function to read a big value | `*const T` | no copy, no changes |
| a function to read or change a run of values | `[]T` / `[]const T` | the length comes along, indexes checked |
| "one thing, or nothing" | `?*T` | null is in the type, nowhere else |
| an address from C, length unknown | `[*]T` (then slice it) | C has no slices |
| text for C | `[:0]const u8` / `[*:0]const u8` | the 0 at the end |
| a value that must outlive its function | not a pointer to a local: an allocator | the stack frame goes ([The stack and the heap](/guide/memory/17-the-stack-and-the-heap)) |

## In the game

A frame buffer for the steps to come: a `Screen` of rows of characters in one slice. Rows are slices into it, a
cell is a `*u8`, and drawing functions take `*Screen`, so they draw into the caller's screen, not a copy. A new
file, `screen.zig`:

<<< @/code/steps/34-pointers/src/screen.zig#screen

`road.zig` draws the race as a frame of three rows: the road straight into row 0 (a slice of the screen), a ruler,
and an arrow under you, written through a pointer to its cell:

<<< @/code/steps/34-pointers/src/road.zig#frame

In `playRace`, a screen in the race's arena:

<<< @/code/steps/34-pointers/src/main.zig#screen-use

and each kilometre prints its frame:

<<< @/code/steps/34-pointers/src/main.zig#frame-print

The tests (and `main.zig`'s `test` block gains `screen.zig`: without it, these tests never run):

<<< @/code/steps/34-pointers/src/screen.zig#tests

Run it (or copy `code/steps/34-pointers`):

```sh
zig build run
```

```text
km 5 at 9:18: leader is H, then A, D
  -------------------H------------------------------
  |..|...|...|...|...|...|...|...|...|...|...|...|..
                     ^ you
```

The game's files (`screen.zig` is new; `road.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/34-pointers/src/main.zig [main.zig]
<<< @/code/steps/34-pointers/src/screen.zig [screen.zig]
<<< @/code/steps/34-pointers/src/road.zig [road.zig]
<<< @/code/steps/34-pointers/src/race.zig [race.zig]
<<< @/code/steps/34-pointers/src/course.zig [course.zig]
<<< @/code/steps/34-pointers/src/field.zig [field.zig]
<<< @/code/steps/34-pointers/src/text.zig [text.zig]
<<< @/code/steps/34-pointers/src/input.zig [input.zig]
<<< @/code/steps/34-pointers/src/map.zig [map.zig]
<<< @/code/steps/34-pointers/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/34-pointers.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal-game/34-pointers) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
