---
title: "Structs"
description: "Grouping values into a type: fields and defaults, struct literals, methods with self, *T versus T, comparing and printing structs."
group: "Structure"
order: 1
step: 10-structs
---

# Structs

The game keeps its riders in two parallel arrays: speeds in one, positions in the other, and the letter worked out
from the index. Rider 3 is "index 3 of each array", and nothing stops one array getting out of step with the other.
A rider is really one thing with a few parts. A **struct** says exactly that: a new type made of named **fields**,
kept together.

<img class="lesson-art" src="/art/agama-structure.svg" alt="Agama, the course's lizard, pointing at a clipboard with a rider card: name A, speed 10.4, position 0" width="400" height="300" />

## Declaring a struct

```zig
const Rider = struct {
    name: u8,
    speed_mps: f64,
    position_m: f64 = 0, // a default value
};
```

`Rider` is now a type, like `f64`. Type names start with a capital letter by convention. Each field has a name and
a type, and can have a **default** used when you don't give one.

## Making one: struct literals

```zig
var a: Rider = .{ .name = 'A', .speed_mps = 10.4 };
```

`.{ ... }` builds a struct whose type comes from where it goes (here, the `Rider` on the left). Each field is set
with `.field = value`. `position_m` takes its default, 0. Leave out a field without a default and it won't build:

```text
error: missing struct field: speed_mps
```

Read and set fields with a dot: `a.position_m`, `a.position_m = 100;`.

## Methods

Functions declared inside a struct belong to it. When the first parameter is the struct itself, conventionally
named `self`, you can call the function with a dot on a value: a **method**.

```zig
const Rider = struct {
    name: u8,
    speed_mps: f64,
    position_m: f64 = 0,

    fn advance(self: *Rider, dt: f64) void {
        self.position_m += self.speed_mps * dt;
    }

    fn finished(self: Rider, distance_m: f64) bool {
        return self.position_m >= distance_m;
    }
};
```

```zig
var a: Rider = .{ .name = 'A', .speed_mps = 10.4 };
a.advance(1);                  // the same as Rider.advance(&a, 1)
const done = a.finished(12_500);
```

### *Rider or Rider: will it change?

The type of `self` says whether the method changes the value:

| `self` is | The method | Call it on |
|---|---|---|
| `Rider` | reads a copy | anything |
| `*const Rider` | reads, without copying | anything |
| `*Rider` | can change the fields | a `var` only |

`advance` moves the rider, so it takes `*Rider`; `finished` only looks, so `Rider` is enough. Calling a changing
method on a `const` won't build:

```text
rider.zig:18:6: error: expected type '*rider.Rider', found '*const rider.Rider'
```

(Zig names a type after the file it's in: `rider.Rider` is the `Rider` in `rider.zig`.)

You don't write `&` or `.*` at the call: `a.advance(1)` passes `&a` for you, and `self.position_m` reaches through
the pointer.

### Names inside a struct

Inside the struct, a method's name hides any function of the same name outside it, and Zig refuses to guess which
you mean:

```text
error: ambiguous reference
```

That happens in the game: a free function `advance` and a method `advance`. The fix is to rename one; the game's
free function becomes `advance_m` ("advance, in metres").

## Making values with .init(...)

Since Part 1, the game has made its stdout writer like this:

```zig
var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
```

Two dots that look like they come from nowhere. Both are the same idea: **when Zig already knows the type a value
must be, `.something` means "`something`, declared inside that type"**. They're called **decl literals**.

- The type is written on the left, `std.Io.File.Writer`, so `.init(...)` means `std.Io.File.Writer.init(...)`: a
  function declared inside the `Writer` struct that makes one (the way a struct's `init` does in the
  [next page](/guide/structure/11-a-race-type)).
- `init`'s first parameter has the type `std.Io.File`, so `.stdout()` means `std.Io.File.stdout()`: a function
  declared inside `File` that gives you the stdout file.

Written out in full, it's the same line:

```zig
var stdout: std.Io.File.Writer = std.Io.File.Writer.init(std.Io.File.stdout(), init.io, &buffer);
```

The same thing with a struct of the game's own:

```zig
const Course = struct {
    name: []const u8,
    distance_m: f64,

    const sprint: Course = .{ .name = "Sprint", .distance_m = 1000 }; // a ready-made value

    fn init(name: []const u8, km: f64) Course { // a function that makes one
        return .{ .name = name, .distance_m = km * 1000 };
    }
};
```

```zig
const a: Course = Course.init("Compile Pass", 12.5); // the long way
const b: Course = .init("Compile Pass", 12.5);       // the same: the type comes from the left
const c: Course = .sprint;                           // a declaration, not a function: no ()
const d: Course = .{ .name = "Loop", .distance_m = 500 }; // a struct literal: the fields themselves
describe(.init("Linker Loop", 12));                  // the parameter's type says what .init means
```

```text
Compile Pass: 12500 m
Compile Pass: 12500 m
Sprint: 1000 m
Loop: 500 m
Linker Loop: 12000 m
```

| You write | It means | When |
|---|---|---|
| `.{ .field = value, ... }` | a value, field by field | you know all the fields |
| `.init(...)` | `T.init(...)`: the type's own function | the type offers a function that makes one |
| `.empty`, `.sprint` | `T.empty`, `T.sprint`: a value declared in the type | a ready-made value (`std.ArrayList`'s `.empty`) |

Without a type to read it from, the dot means nothing:

```zig
const a = .init(12.5); // which type's init?
```

```text
e.zig:8:16: error: type '@EnumLiteral()' not a function
```

So the type has to be somewhere Zig can see it: on the left (`const a: Course = .init(...)`), in a parameter, or
in a return type.

### &stdout.interface

The line after it is

```zig
const out = &stdout.interface;
```

`interface` is a field of the `File.Writer` struct: the part every kind of writer has in common (a file, a fixed
buffer, a growing one), with `print`, `writeAll` and `flush`. Code that prints takes a `*std.Io.Writer`, so it works
with any of them; `&` gives the address of that field inside `stdout`. A pointer, not a copy, because writing changes
it (what's in the buffer), and the change has to happen in `stdout` itself. The same goes for readers: `&stdin.interface`.

## Structs are values

Like arrays, structs are copied when assigned or passed by value, and `==` doesn't compare them:

```text
error: operator == not allowed for type 'rider.Rider'
```

`std.meta.eql(a, b)` compares field by field. `{any}` prints every field:

```text
.{ .name = 65, .speed_mps = 10.4, .position_m = 10.4 }
```

(`name` shows as 65: it's a `u8`, printed as a number by `{any}`.)

## Arrays of structs

An array of `Rider`s replaces the parallel arrays: one index, one rider, all of its fields together.

```zig
var field: [8]Rider = undefined;
for (&field, field_speeds_mps, 0..) |*rider, speed_mps, i| {
    rider.* = .{ .name = riderName(i), .speed_mps = speed_mps };
}
```

`undefined` leaves the array unfilled; the loop fills every rider before any is read. Functions take a slice of
riders, `[]Rider` to change them or `[]const Rider` to read them, exactly like slices of numbers.

::: tip Try it
Add a field `team: []const u8 = "Team Allocator"` to `Rider`, make two riders, change one's team, and print both
with `{any}`. Then try to call `advance` on a `const` rider.
:::

## Parallel arrays or structs

| | Parallel arrays | An array of structs |
|---|---|---|
| a rider's data | spread across arrays, joined by index | in one place |
| adding a field | a new array, and every loop changes | a new field |
| passing a rider to a function | several values | one value |
| risk | arrays getting out of step | none of that |

Part 13 comes back to when parallel arrays win (data-oriented design, for speed); for the game's logic, structs
read better.

## In the game

The parallel arrays become one array of `Rider`s. A `Rider` knows its name, speed and position, how to move on, and
whether it has finished. Below `dt_s`:

<<< @/code/steps/10-structs/src/main.zig#rider

In `main`, the field is built from the speeds and the loop asks the riders themselves:

<<< @/code/steps/10-structs/src/main.zig#main

The field functions now take slices of riders (the parameter is called `field`, because a file-level `riders`
constant already holds the rider count):

<<< @/code/steps/10-structs/src/main.zig#field

<<< @/code/steps/10-structs/src/main.zig#draw

The tests build riders with a small helper:

<<< @/code/steps/10-structs/src/main.zig#helper

and two new tests check the struct itself, at the end of the file:

<<< @/code/steps/10-structs/src/main.zig#tests

Run it (or copy `code/steps/10-structs`). The race prints exactly what it printed before: the same race, better
organised.

```sh
zig build run
```

```text
km 1 at 1:37: leader is B
  ---B----------------------------------------------
...
km 12 at 19:14: leader is B
  -------------------------------------------EGAHB--
B wins in 20:02
```

Here's everything, the whole `src/main.zig` after this step:

<<< @/code/steps/10-structs/src/main.zig

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the code above.

<<< @/code/diffs/10-structs.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/structure/10-structs) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
