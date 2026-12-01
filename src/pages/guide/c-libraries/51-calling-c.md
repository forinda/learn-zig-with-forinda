---
title: "Calling C"
description: "Why C still matters, how Zig reads C headers (translate-c, in the build: there's no @cImport in 0.17), C's types in Zig, C strings, compiling C files in build.zig, and libc."
group: "C libraries"
order: 1
step: 51-calling-c
---

# Calling C

An enormous amount of useful code is written in C: databases, compression, image formats, cryptography, the
operating system's own interfaces. It's been tested for decades and runs everywhere. A language that can't use it
has to rewrite it, and that's years of work and new bugs. Zig was designed to use C directly: no wrapper generator
to install, no glue language, no C compiler to find, because Zig contains one.

<img class="lesson-art" src="/art/agama-c.svg" alt="Agama, the course's lizard, beside a big letter C and a database drum" width="400" height="300" />

This step starts small, with a C file of the game's own, so the mechanics are clear before a real library arrives.

## A C file

`src/c/pace.h` declares two functions, and `src/c/pace.c` defines them:

```c
double pace_kmh(double metres, unsigned seconds);
int format_pace(char *buf, size_t len, double kmh);
```

```c
int format_pace(char *buf, size_t len, double kmh) {
    return snprintf(buf, len, "%.1f km/h", kmh);
}
```

In C, a function is declared in a **header** (`.h`: what it's called and its types) and defined in a **source file**
(`.c`: what it does). Code that uses the function includes the header; the compiled source is linked in.

## Compiling C in build.zig

Zig compiles C itself. The C file joins a module like a Zig file would:

```zig
const sim = b.createModule(.{
    .root_source_file = b.path("src/sim/root.zig"),
    .target = target,
    .optimize = optimize,
    .link_libc = true,  // pace.c calls snprintf, from the C library
});
sim.addCSourceFile(.{ .file = b.path("src/c/pace.c"), .flags = &.{ "-std=c99", "-Wall", "-Wextra" } });
```

`.flags` are what you'd give any C compiler: the C standard, warnings, `-D` definitions. Because it's Zig compiling
it, the C is built for whatever `-Dtarget` says, cross-compiling included: `zig build -Dtarget=x86_64-windows`
builds `pace.c` for Windows too, with nothing else installed.

**libc** is C's standard library (`printf`, `snprintf`, `malloc`, files). Zig programs don't need it, and until now
the game hasn't used it. `.link_libc = true` brings it in, and Zig carries libc for every target it supports, so that
works when cross-compiling too.

## Reading a header: translate-c

To call the functions, Zig needs their declarations. Zig doesn't read a C header in your Zig code. The **build**
translates it into Zig, as a module:

```zig
const pace_h = b.addTranslateC(.{ .root_source_file = b.path("src/c/pace.h"), .target = target, .optimize = optimize });
sim.addImport("c", pace_h.createModule());
```

```zig
const c = @import("c"); // the header, as Zig
```

What translate-c wrote for the two functions:

```zig
pub extern fn pace_kmh(metres: f64, seconds: c_uint) f64;
pub extern fn format_pace(buf: [*c]u8, len: usize, kmh: f64) c_int;
```

`extern fn` declares a function defined elsewhere, called the C way; the linker connects it to the compiled `pace.c`.
Translation is a step like any other (`translate-c` in `--summary all`), and cached.

::: warning Older Zig code uses @cImport
Earlier versions of Zig let a Zig file translate C itself: `const c = @cImport({ @cInclude("pace.h"); });`. You'll see it in
older code and tutorials. In 0.17 it's gone:

```text
a.zig:1:11: error: invalid builtin function: '@cImport'
```

Translating in the build is the replacement: the C is visible in `build.zig`, where the flags and include paths
already are, and it's cached like everything else.
:::

## C's types in Zig

C's types don't map one-to-one to Zig's, because C's sizes depend on the system: an `int` is "at least 16 bits".
Zig has types that mean exactly "whatever C's is here":

| C | Zig | Note |
|---|---|---|
| `int`, `unsigned`, `long` | `c_int`, `c_uint`, `c_long` | the size C uses on the target |
| `double`, `float` | `f64`, `f32` | |
| `size_t` | `usize` | |
| `char *` | `[*c]u8` | a **C pointer**: might be null, might point at one byte or many; nobody knows |
| `const char *` (a string) | `[*c]const u8`, or `[*:0]const u8` when you know | bytes up to a 0 |
| `T *` that may be NULL | `?*T` | an optional pointer: the null is in the type |

`[*c]` is the translator saying "I don't know": C's pointer type doesn't tell. Zig code shouldn't keep using it.
Turn it into something precise as soon as you know what it is: a slice, an optional pointer, a sentinel pointer.

## C strings

A C string is a pointer to bytes ending in a `0` byte: no length, the 0 marks the end. A Zig slice is a pointer and a
length, with no 0. So crossing the boundary means converting:

| From | To | How |
|---|---|---|
| a Zig string literal | C | just pass it: literals have a 0 at the end (`*const [5:0]u8`) |
| a Zig slice `[]const u8` | C | needs a 0 after it: `[:0]const u8` slices have one (`allocator.dupeSentinel(u8, s, 0)` makes one) |
| a C string | a Zig slice | `std.mem.span(ptr)` counts up to the 0 |
| a Zig buffer | C, to write into | pass `buf.ptr` and `buf.len`, then find out how much C wrote |

`format_pace` is the last case. It writes into our buffer, and like `snprintf` it returns the length the whole text
**needed**. If that's the buffer's length or more, the text was cut short. C leaves it to you to check; the Zig side
turns it into an error:

```zig
pub fn formatPace(buf: []u8, kmh: f64) error{NoSpaceLeft}![]const u8 {
    const needed = c.format_pace(buf.ptr, buf.len, kmh);
    if (needed < 0 or needed >= buf.len) return error.NoSpaceLeft;
    return buf[0..@intCast(needed)];
}
```

That small function is the whole idea of this part in miniature: C returns a number that means something; Zig code
gets an error or a slice. The rest of the game never sees `c_int` or `[*c]`.

::: tip Try it
Change `format_pace` to print two decimals and run the tests: which one catches it? Then try
`zig build -Dtarget=x86_64-windows` and `file zig-out/bin/tour.exe`: C included, from your machine.
:::

## In the game

The C, compiled and translated in `build.zig`:

<<< @/code/steps/51-calling-c/build.zig#c

and wrapped in `src/sim/pace.zig`:

<<< @/code/steps/51-calling-c/src/sim/pace.zig#pace

After each race, the winner's average speed:

<<< @/code/steps/51-calling-c/src/main.zig#pace

```text
winner: G (Generic)
average: 35.1 km/h
```

The game's files (`src/c/` and `pace.zig` are new):

::: code-group
<<< @/code/steps/51-calling-c/build.zig [build.zig]
<<< @/code/steps/51-calling-c/src/c/pace.h [c/pace.h]
<<< @/code/steps/51-calling-c/src/c/pace.c [c/pace.c]
<<< @/code/steps/51-calling-c/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/51-calling-c/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/51-calling-c/src/main.zig [main.zig]
<<< @/code/steps/51-calling-c/src/stats.zig [stats.zig]
<<< @/code/steps/51-calling-c/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/51-calling-c/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/51-calling-c/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/51-calling-c/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/51-calling-c/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/51-calling-c/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/51-calling-c/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/51-calling-c/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/51-calling-c/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/51-calling-c/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/51-calling-c/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/51-calling-c/src/loop.zig [loop.zig]
<<< @/code/steps/51-calling-c/src/keys.zig [keys.zig]
<<< @/code/steps/51-calling-c/src/terminal.zig [terminal.zig]
<<< @/code/steps/51-calling-c/src/screen.zig [screen.zig]
<<< @/code/steps/51-calling-c/src/road.zig [road.zig]
<<< @/code/steps/51-calling-c/src/input.zig [input.zig]
<<< @/code/steps/51-calling-c/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/51-calling-c.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/c-libraries/51-calling-c) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
