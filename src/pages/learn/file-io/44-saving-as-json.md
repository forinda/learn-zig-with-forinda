---
title: "Saving as JSON"
description: "Check your understanding of std.json, how types map to JSON, versions in a save file and safe writes."
group: "File I/O"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 44-json-save
competency: "I can read and write files safely"
---

# Saving as JSON

**Read first:** [Saving as JSON](/guide/file-io/44-saving-as-json) in the Guide. This lesson checks you understood it.

## Recall

::: quiz Why does the game write save.json.tmp and then rename it, instead of writing save.json directly?
- [ ] A rename is faster than a write
- [ ] JSON files must be written under a temporary name first
- [x] A crash halfway through a write would leave a broken save; a rename swaps in the whole new file in one step
- [ ] So two games can save at the same time

Anyone reading `save.json` sees all of the old file or all of the new one, never half.
:::

::: quiz Why does the save file have a version number from the very first version?
- [ ] std.json requires one
- [x] So a later game can tell an old save from a new one, refuse saves from newer games, and migrate older ones
- [ ] To count how many times it was saved
- [ ] So the file is valid JSON

Without it, the first change to the format leaves you guessing what a file is.
:::

## Predict

```zig
const Entry = struct { terrain: enum { flat, climb }, rider: u8, ok: bool };
try std.json.Stringify.value(Entry{ .terrain = .climb, .rider = 'H', .ok = true }, .{}, &out.writer);
std.debug.print("{s}\n", .{out.written()});
```

::: quiz What does it print?
- [ ] {"terrain":"climb","rider":"H","ok":true}
- [ ] {"terrain":1,"rider":72,"ok":true}
- [x] {"terrain":"climb","rider":72,"ok":true}
- [ ] {"terrain":.climb,"rider":'H',"ok":true}

An enum is written as its name; a `u8` is a number, so `'H'` is 72.
:::

## Fix it

`loadSeason`, reading the version first:

```zig
const Header = struct { version: u32 };
const header = std.json.parseFromSliceLeaky(Header, arena, text, .{}) catch return error.BadSave;
if (header.version > version) return error.NewerSave;
```

```text
error: 'save.test.a season saved loads back the same' failed:
error: 'save.test.a save from a newer game, or not JSON at all, is refused' failed:
       expected error.NewerSave, found error.BadSave
```

::: quiz What's wrong?
- [ ] Header needs a default version
- [ ] The comparison should be >=
- [x] The file has more fields than Header, and without .ignore_unknown_fields = true they're an error, so every save is "bad"
- [ ] parseFromSliceLeaky can't be used with an arena

`.{ .ignore_unknown_fields = true }` reads just the version and skips the rest.
:::

## Build it

### Exercise

Version 2 of the save adds `best_rider: ?[]const u8`, the rider with the most wins (or `null`). Raise `version` to 2.
A version-1 save must still load: read it as the old type, then **migrate** it (work out `best_rider` from its
wins). Tests first, in a `tmpDir`: a version-1 file written by hand loads with the right `best_rider`; a version-2
file round-trips; version 3 is refused.

```sh
zig build test --summary all
```
