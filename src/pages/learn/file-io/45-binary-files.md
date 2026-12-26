---
title: "Binary files"
description: "Check your understanding of magic bytes, byte order, inline for over a struct's fields and reading untrusted bytes."
group: "File I/O"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 45-binary-file
competency: "I can save data in a file format of my own, text or binary"
---

# Binary files

**Read first:** [Binary files](/guide/file-io/45-binary-files) in the Guide. This lesson checks you understood it.

## Recall

::: quiz Why not write a struct's memory straight into the file?
- [ ] Zig doesn't allow reading a struct's bytes
- [x] Slices are addresses that mean nothing next run, there are padding gaps, and the bytes are in this machine's order
- [ ] It would be too slow
- [ ] Structs are always bigger than files allow

A format is written field by field, each in a form the format defines.
:::

::: quiz Why does writeRecord need inline for rather than for?
- [ ] inline for is faster
- [ ] A struct's fields can't be counted while running
- [x] Each field has a different name and type, and @field and writeInt(T, ...) need them while compiling: inline for makes one copy of the body per field
- [ ] for can't loop over two lists at once

The loop is unrolled: three fields, three copies, each with its own `name` and `T`.
:::

::: quiz A file's count field says 4,000,000,000 records. What should the reader do?
- [ ] Allocate them: the file says so
- [x] Not trust it: counts and lengths from a file must be bounded (a u16 count, or a check) before allocating
- [ ] Read until EndOfStream and ignore the count
- [ ] Crash: the file is broken

A count used straight in `alloc` lets one bad file ask for gigabytes.
:::

## Predict

```zig
var buf: [4]u8 = undefined;
var w: std.Io.Writer = .fixed(&buf);
try w.writeInt(u16, 513, .big);
try w.writeInt(u16, 513, .little);
std.debug.print("{x}\n", .{w.buffered()});
```

::: quiz What does it print? (513 is 0x0201.)
- [ ] 02010201
- [x] 02010102
- [ ] 01020201
- [ ] 0201

Big-endian puts the biggest byte first (`02 01`), little-endian the smallest (`01 02`).
:::

## Fix it

`loadBests`, without one line:

```zig
var r: std.Io.Reader = .fixed(data);
_ = r.take(magic.len) catch return error.NotABestFile;
if (try r.takeInt(u8, .big) > version) return error.NewerBestFile;
```

```text
error: 'best.test.a file that isn't a best-times file is refused' failed:
       expected error.NotABestFile, found error.EndOfStream
```

::: quiz What's missing?
- [ ] A bigger limit on the file
- [x] Checking the four bytes are TTBT: without it any file is read as best times, until it runs out
- [ ] Reading the version as a u16
- [ ] A try before r.take

`if (!std.mem.eql(u8, start, magic)) return error.NotABestFile;` catches the wrong file before reading anything else.
:::

## Build it

### Exercise

Add a **checksum** to the end of `best.bin`: the sum of every byte before it, as a big-endian `u32`
(`std.hash.Crc32` if you'd like a real one). `loadBests` checks it and returns `error.Corrupt` on a mismatch. Raise
the version to 2. Tests first: a round trip still works; changing any one byte of a saved file gives
`error.Corrupt`.

```sh
zig build test --summary all
```
