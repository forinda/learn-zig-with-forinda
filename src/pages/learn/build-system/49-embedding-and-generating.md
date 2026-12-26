---
title: "Embedding and generating"
description: "Check your understanding of @embedFile, anonymous imports, build-time generators and declaring what build.zig reads."
group: "The build system"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 49-embed-and-generate
competency: "I can describe a project in build.zig with several programs and modules"
---

# Embedding and generating

**Read first:** [Embedding and generating](/guide/build-system/49-embedding-and-generating) in the Guide. This lesson
checks you understood it.

## Recall

::: quiz Why is the generator built with .target = b.graph.host?
- [ ] Generators must always be built in Debug
- [x] It runs while building, on this computer, so it must be built for this computer whatever -Dtarget the game uses
- [ ] host means it's built only once
- [ ] So it can read files

Building the game for Windows on Linux still runs a Linux generator.
:::

::: quiz A new course file in courses/ wasn't noticed until dependOnDirectoryContents was added. Why?
- [ ] addFileArg doesn't track files
- [ ] The generator caches its output forever
- [x] Zig caches what build() decided, and build() listed the folder itself: unless told, Zig doesn't know that answer depends on the folder
- [ ] .txt files are ignored by the cache

Whatever `build.zig` reads from disk must be declared, or the build acts on old information.
:::

## Predict

`src/help.txt` holds `hello` and a newline.

```zig
const help = @embedFile("help.txt");
std.debug.print("{s} {d}\n", .{ @typeName(@TypeOf(help)), help.len });
```

::: quiz What does it print?
- [ ] []const u8 6
- [x] *const [6:0]u8 6
- [ ] []u8 5
- [ ] *const [5:0]u8 5

An embedded file is a string constant like a literal: a pointer to an array of its bytes (newline included), with
a 0 after it.
:::

## Fix it

The generator, writing each course:

```zig
try w.print("    .{{ .name = \"{s}\", .text = \"{s}\" }},\n", .{ file.name, file.text });
```

```text
.zig-cache/o/fd296f6d6a94b3ca12809895331145ee/builtin_courses.zig:3:101: error: string literal contains invalid byte: '\n'
```

::: quiz What's wrong?
- [ ] The course files have Windows line endings
- [ ] {s} can't print text with newlines
- [x] The text goes into a Zig string literal unescaped: its newlines and quotes must become \n and \", which std.zig.fmtString does (with {f})
- [ ] The generated file needs a .zig extension

Generated code has to be valid code. `.{ std.zig.fmtString(file.name), std.zig.fmtString(file.text) }` with `{f}`.
:::

## Build it

### Exercise

A generated table of speeds: `tools/gen_speeds.zig` writes `speeds.zig` with `pub const by_gradient = [_]f64{...}`, a
rider's speed for every whole gradient from -10% to 10%, worked out with the same rule as `speedFor`. The game imports
it as `speeds` and uses it in place of calling `speedFor` for whole gradients. Tests first: the table has 21 entries,
and each equals `speedFor` for its gradient. (Then ask yourself whether this one would be better as `comptime`.)

```sh
zig build test --summary all
```
