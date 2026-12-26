---
title: "A log"
description: "Check your understanding of append-only logs, the record format, little-endian numbers, checksums and tombstones."
group: "A key-value database"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-log
competency: "I can store data so it survives a crash"
---

# A log

**Read first:** [A log](/projects/kv-database/01-a-log) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does kv append every change instead of overwriting a key's old value?
- [ ] Appending uses less disk space
- [x] A crash can only damage the record being written at the end; everything already written stays exactly as it was
- [ ] Files can't be overwritten in Zig
- [ ] Overwriting needs a checksum and appending doesn't

Overwriting in place can leave a value half old, half new.
:::

::: quiz How is a deletion stored?
- [ ] The key's records are removed from the file
- [ ] The file is rewritten without the key
- [x] A tombstone record is appended: the key, with a value length of 0xFFFFFFFF
- [ ] The key's value is set to an empty string

Nothing already written changes, so a deletion is a record too.
:::

::: quiz What does the CRC-32 checksum protect against?
- [x] Accidental damage: a changed bit, a burst of changed bits, a record cut off
- [ ] Someone changing the file on purpose
- [ ] Two programs writing at once
- [ ] Running out of disk space

Someone changing the file on purpose would just recompute it.
:::

## Predict

```zig
var bytes: [4]u8 = undefined;
std.mem.writeInt(u32, &bytes, 6, .little);
std.debug.print("{any}\n", .{bytes});
```

::: quiz What does it print?
- [ ] { 0, 0, 0, 6 }
- [x] { 6, 0, 0, 0 }
- [ ] { 6 }
- [ ] 6

Little-endian: the smallest byte first. A key of 6 bytes starts its header with `06 00 00 00`.
:::

## Fix it

```zig
std.mem.writeInt(u32, header[4..8], key.len, .little);
```

```text
src/log.zig:44:44: error: expected type 'u32', found 'usize'
src/log.zig:44:44: note: unsigned 32-bit int cannot represent all possible unsigned 64-bit values
```

::: quiz What's wrong, and why is the fix safe here?
- [ ] writeInt needs .big
- [x] The length is a usize and the header holds a u32: `@intCast(key.len)`, safe because `write` already refused keys of 0xFFFFFFFF bytes or more
- [ ] header[4..8] should be header[4..7]
- [ ] key.len should be key.len - 1

`@intCast` panics in safe builds if the value doesn't fit; the check before it makes sure it does.
:::

## Build it

### Exercise

A `kv list` command that prints every live key and its value, each once, in the order they were first set. It reads
the log once. Tests first: after setting `a`, `b`, `a` again and deleting `b`, the list is just `a` with its second
value.

```sh
zig build test --summary all
```
