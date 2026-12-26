---
title: "Calling C"
description: "Check your understanding of translate-c, compiling C in build.zig, C types and C strings."
group: "C libraries"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 51-calling-c
competency: "I can call a C library from Zig"
---

# Calling C

**Read first:** [Calling C](/guide/c-libraries/51-calling-c) in the Guide. This lesson checks you understood it.

## Recall

::: quiz In Zig 0.17, how does Zig code get a C header's declarations?
- [ ] const c = @cImport({ @cInclude("pace.h"); });
- [x] build.zig translates the header (b.addTranslateC) and adds it as a module: @import("c")
- [ ] By including the .h file with @embedFile
- [ ] Zig reads .h files directly with @import("pace.h")

`@cImport` is gone in 0.17 ("invalid builtin function"); translation happens in the build.
:::

::: quiz translate-c turns char *buf into [*c]u8. What does [*c] mean?
- [ ] A pointer to exactly one byte
- [ ] A slice with a length
- [x] A C pointer: it might be null, and might point at one byte or many; C's type doesn't say which
- [ ] A pointer to a 0-terminated string

Zig code turns `[*c]` into something precise (a slice, `?*T`, `[*:0]`) as soon as it knows what it is.
:::

::: quiz How do you turn a 0-terminated C string into a Zig slice?
- [ ] @ptrCast it to []const u8
- [x] std.mem.span(ptr): it counts up to the 0
- [ ] ptr[0..] with no end
- [ ] You can't: C strings have no length

A slice is a pointer and a length; a C string has only the 0 to say where it ends.
:::

## Predict

```zig
var buf: [4]u8 = undefined;
const n = c.format_pace(&buf, buf.len, 35.43); // snprintf(buf, len, "%.1f km/h", kmh)
std.debug.print("{d} [{s}]\n", .{ n, std.mem.sliceTo(&buf, 0) });
```

::: quiz What does it print?
- [ ] 4 [35.4]
- [x] 9 [35.]
- [ ] -1 []
- [ ] 9 [35.4 km/h]

`snprintf` writes what fits (3 characters and the 0) and returns the length the whole text needed, 9. A return of
`len` or more means "cut short".
:::

## Fix it

`formatPace`, without its check:

```zig
pub fn formatPace(buf: []u8, kmh: f64) error{NoSpaceLeft}![]const u8 {
    const needed = c.format_pace(buf.ptr, buf.len, kmh);
    return buf[0..@intCast(needed)];
}
```

```text
error: 'pace.test.a pace as text, and a buffer too small for it' terminated with signal ABRT with stderr:
       thread 1606168 panic: index out of bounds: index 9, len 4
```

::: quiz What's wrong?
- [ ] format_pace should be declared with a slice
- [ ] The buffer must be 0-terminated first
- [x] C returned the length it needed, not what it wrote: 9 doesn't fit in 4, so check it (needed >= buf.len is an error) before slicing
- [ ] @intCast fails on 9

C leaves checking to you. Zig's bounds check caught it here; in C it would have read past the buffer.
:::

## Build it

### Exercise

A C function of your own in `src/c/pace.c`: `const char *gradient_label(double pct)` returning `"flat"`, `"rolling"`
(under 3%), `"climb"` or `"steep"` (8% and over), and `"descent"` for anything below -1%. Declare it in `pace.h`, wrap
it in `pace.zig` as `gradientLabel(pct: f64) []const u8` (with `std.mem.span`), and show it for each segment in the
course summary. Tests first, in `pace.zig`: a value in each band.

```sh
zig build test --summary all
```
