---
title: "Saving as JSON"
description: "Writing structs as JSON and reading them back with std.json, how Zig types map to JSON, versions in a save file, and writing a file so a crash can't lose it."
group: "File I/O"
order: 2
step: 44-json-save
---

# Saving as JSON

Close the game and the season is gone: three races won, and next time the standings start from nothing. To keep
them, the program has to write them down in a form it can read back. That's a **file format**, and you have to pick
one.

## Why JSON

You could invent a format (`Heap 2` on a line, say), and for something this small that would work. But every format
you invent needs its own writer and its own parser, with its own bugs, and nothing else can read it. **JSON** is a
format almost everything already reads: browsers, every language, people. A season in JSON looks like this:

```json
{
  "version": 1,
  "races": 3,
  "wins": [
    { "name": "Errdefer", "wins": 1 },
    { "name": "Flush", "wins": 1 }
  ]
}
```

Objects in `{}` with named fields, arrays in `[]`, strings in quotes, numbers, `true`/`false`, `null`. That's all of
it. And `std.json` reads and writes it straight from and to your structs.

## A struct to JSON

`std.json.Stringify.value` writes any value as JSON, to any writer:

```zig
const Win = struct { name: []const u8, wins: u32 };
const Season = struct { version: u32 = 1, races: u32, wins: []const Win };

var json: std.Io.Writer.Allocating = .init(gpa);
defer json.deinit();
try std.json.Stringify.value(season, .{ .whitespace = .indent_2 }, &json.writer);
// json.written() is a season in JSON, like the one above
```

`.whitespace = .indent_2` makes it readable to people; leave it out for the most compact form, all on one line. No
code per field: `Stringify` looks at the struct's type while compiling and writes each field by its name.

## JSON to a struct

The other way, `std.json.parseFromSlice` reads text into a type you name:

```zig
const parsed = try std.json.parseFromSlice(Season, gpa, text, .{});
defer parsed.deinit();
const season = parsed.value;   // a Season, with its strings and slices
```

The strings and the `wins` slice need memory, so parsing allocates, and `parsed.deinit()` frees all of it at once.
`season` is only good until then.

When the result goes into an arena anyway, `parseFromSliceLeaky` skips the wrapper: it allocates from the arena and
returns the value, and the arena frees it with everything else. The name says why: called with a `gpa`, it would leak.

```zig
const season = try std.json.parseFromSliceLeaky(Season, arena, text, .{});
```

## How types map

| Zig | JSON | Note |
|---|---|---|
| struct | object | fields by name |
| slice or array | array | |
| `[]const u8` | string | |
| integers, floats | number | |
| `bool` | `true` / `false` | |
| optional | the value, or `null` | |
| enum | string | `.climb` is `"climb"` |
| `u8` | **number** | a `u8` is a byte, not a character: rider `'H'` is `72` |

That last row catches people. A rider's letter as a `u8` saves as `"rider":72`; save the name (a string) instead.

## When the file doesn't match

A file is input from outside, and it might not be what you wrote: an older version, a hand edit, a different
program's file. Parsing checks it against the type and fails with a reason:

| The text has | Error |
|---|---|
| a field the struct doesn't | `error.UnknownField` (or skipped, with `.ignore_unknown_fields = true`) |
| no value for a field without a default | `error.MissingField` |
| `"terrain": "hill"` for an enum without `.hill` | `error.InvalidEnumTag` |
| `-1` for a `u32` | `error.Overflow` |
| something that isn't JSON, or stops halfway | `error.SyntaxError`, `error.UnexpectedEndOfInput` |

A field with a default value (`version: u32 = 1`) may be missing: the default fills it.

## Versions

The game will change, and so will what it saves. Next month a season might record best times or a player's name.
An old save then lacks a field, and a new save has one an older game doesn't know. Put a **version number** in the
file from the very first one, and the program can tell which it's looking at:

```zig
const Header = struct { version: u32 };
const header = std.json.parseFromSliceLeaky(Header, arena, text, .{ .ignore_unknown_fields = true }) catch return error.BadSave;
if (header.version > version) return error.NewerSave;   // written by a newer game: don't guess
```

Read only the version first (ignoring everything else), then decide:

- **newer than this game**: refuse, with a clear message. Guessing would misread it.
- **the same**: read it.
- **older**: read it as the old type and **migrate** it: fill in what the old version didn't have. (The lesson's
  exercise.)

The version costs one field, and without it, the first change to the format leaves you guessing.

## Saving safely

`writeFile` empties the file, then writes. If the program crashes or the power goes in between, the save is half
written, or empty, and the old season is gone too. The fix is a standard one: write the new file under another name,
then **rename** it over the old one.

```zig
try dir.writeFile(io, .{ .sub_path = "save.json.tmp", .data = json.written() });
try dir.rename("save.json.tmp", dir, "save.json", io);
```

A rename within a folder replaces the file in one step: anyone reading `save.json` sees either the whole old file or
the whole new one, never half. A crash before the rename leaves the old save untouched (and a stray `.tmp` file, which
the next save replaces).

::: tip Try it
Play a race, then open `save.json` in an editor and change a win count. Start the game: it believes you. Now break
the file (delete a `}`) and start it again.
:::

## In the game

`save.zig` is new: the season's format, a safe save, and a load that tells a missing file (a first season) from a
broken one:

<<< @/code/steps/44-json-save/src/save.zig#season

<<< @/code/steps/44-json-save/src/save.zig#save

<<< @/code/steps/44-json-save/src/save.zig#load

`main.zig` loads the season before the first race and saves after each one:

<<< @/code/steps/44-json-save/src/main.zig#load-season

```text
welcome back: 3 races so far
  1  Buffer
  1  Errdefer
  1  Flush
```

and with a broken file:

```text
note: the save file can't be used (BadSave); starting a new season
```

The tests do it all in a `tmpDir`: a round trip, no file, a newer version, not JSON at all, and no `.tmp` left behind.

The game's files (`save.zig` is new):

::: code-group
<<< @/code/steps/44-json-save/src/main.zig [main.zig]
<<< @/code/steps/44-json-save/src/save.zig [save.zig]
<<< @/code/steps/44-json-save/src/course_files.zig [course_files.zig]
<<< @/code/steps/44-json-save/src/course.zig [course.zig]
<<< @/code/steps/44-json-save/src/season.zig [season.zig]
<<< @/code/steps/44-json-save/src/sim.zig [sim.zig]
<<< @/code/steps/44-json-save/src/race.zig [race.zig]
<<< @/code/steps/44-json-save/src/loop.zig [loop.zig]
<<< @/code/steps/44-json-save/src/keys.zig [keys.zig]
<<< @/code/steps/44-json-save/src/terminal.zig [terminal.zig]
<<< @/code/steps/44-json-save/src/screen.zig [screen.zig]
<<< @/code/steps/44-json-save/src/road.zig [road.zig]
<<< @/code/steps/44-json-save/src/field.zig [field.zig]
<<< @/code/steps/44-json-save/src/text.zig [text.zig]
<<< @/code/steps/44-json-save/src/input.zig [input.zig]
<<< @/code/steps/44-json-save/src/map.zig [map.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/44-json-save.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/file-io/44-saving-as-json) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
