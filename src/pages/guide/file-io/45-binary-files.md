---
title: "Binary files"
description: "A file format of your own in bytes: magic bytes, a version, byte order, writing any struct field by field with inline for, and reading input you can't trust."
group: "File I/O"
order: 3
step: 45-binary-file
---

# Binary files

JSON is text: numbers written as digits, names in quotes, field names repeated for every record. That's what makes it
easy to read and to debug. It's also bigger and slower than it needs to be, and every number goes through a
conversion to text and back.

A **binary** format stores values as the bytes they are in memory. A number is 4 bytes whatever its size; a name is a
length and its bytes; nothing is named, because the format itself says what comes where. The game's best times, as
binary, then as JSON:

```text
00000000: 5454 4254 0100 020c 436f 6d70 696c 6520  TTBT....Compile
00000010: 5061 7373 0546 6c75 7368 0000 04f6 0b4c  Pass.Flush.....L
00000020: 696e 6b65 7220 4c6f 6f70 0642 7566 6665  inker Loop.Buffe
00000030: 7200 0004 b2                             r....
```

53 bytes, against 113 for the same two records in compact JSON. For two records that doesn't matter. For a recording
of a race (positions, many times a second) it does, and for the Networking part, where every message is bytes on a
wire, it's how things are done. This page is about designing a binary format and reading one safely.

(That listing is `xxd best.bin`: each line is 16 bytes in hex, then the same bytes as text where they're printable.)

## The shape of a format

Almost every binary format starts the same way:

| Bytes | Here | What for |
|---|---|---|
| **magic bytes** | `TTBT` | "this is a best-times file": a check before reading anything else |
| **version** | `01` | as in JSON: so the format can change |
| **count** or **length** | `00 02` | how many records follow, so the reader knows when to stop |
| the records | | |

PNG files start with `\x89PNG`, ZIP files with `PK`, Zig's own compiled code with `\x7fELF` on Linux. The magic
bytes catch the commonest mistake there is: reading the wrong file. Without them, a PNG renamed to `best.bin`
would be read as best times, and its bytes would make nonsense records.

## Byte order

A `u32` is 4 bytes, and there are two ways to put them in a row. 1270 is `0x000004f6`:

```zig
var bytes: [4]u8 = undefined;
std.mem.writeInt(u32, &bytes, 1270, .big);     // 00 00 04 f6: biggest byte first
std.mem.writeInt(u32, &bytes, 1270, .little);  // f6 04 00 00: smallest byte first
const back = std.mem.readInt(u32, &bytes, .little);  // 1270
```

Your computer is almost certainly **little-endian** inside. Network protocols are traditionally **big-endian**
("network byte order"), and so are many file formats. It doesn't matter which a format picks; what matters is that it
picks one and says so, because a file written on one machine must read the same on every other. Read `00 00 04 f6`
in the wrong order and 1270 seconds become 4127457280.

A `std.Io.Writer` and `std.Io.Reader` do this as they go: `writeInt(u32, value, .big)` and `takeInt(u32, .big)`.

## Why not write the struct's memory?

It's tempting: a struct is already bytes in memory, so write those. Three reasons not to:

```zig
const Best = struct { course: []const u8, rider: []const u8, time_s: u32 };
// @sizeOf(Best) is 40: two slices (a pointer and a length each) and a number, plus padding
```

- **Pointers.** A slice is an address and a length. The address means nothing in another run of the program; the
  text it points at isn't in the struct at all.
- **Padding.** `struct { a: u8, b: u32 }` is 8 bytes, not 5: Zig lays fields out with gaps so each is aligned, and
  may reorder them. The gaps are whatever was in memory.
- **Byte order.** The memory is in your machine's order, not the format's.

So a format is written **field by field**, each in a form the format defines. (`extern struct` and `packed struct`
fix the layout for talking to C and to hardware; the C libraries part uses them. Slices still can't go in.)

## Every field, without writing each one

Writing field by field for every record type by hand gets long. But Zig can look at a type while compiling: `@typeInfo`
describes it, and `inline for` repeats a loop's body for each field, with that field's type known in each copy:

```zig
fn writeRecord(w: *std.Io.Writer, value: anytype) !void {
    const info = @typeInfo(@TypeOf(value)).@"struct";
    inline for (info.field_names, info.field_types) |name, T| {
        const field = @field(value, name);   // value.course, value.rider, value.time_s
        if (T == []const u8) {
            try w.writeInt(u8, @intCast(field.len), .big);
            try w.writeAll(field);
        } else try w.writeInt(T, field, .big);
    }
}
```

An ordinary `for` can't do this: `name` is different text on each pass, and `@field` needs it while compiling. `T` is
a different type on each pass, and `writeInt(T, ...)` needs that while compiling too. `inline for` unrolls the loop,
so the compiler sees three copies of the body, one per field, each with its own `name` and `T`. The `if (T == ...)`
is decided while compiling too: each copy keeps only the branch for its type.

Reading is the same loop, with `takeInt` and `take`, filling in `@field(value, name)`. Add a field to `Best` and both
follow, with no other change. That's how `std.json` works too.

::: warning A text field's length is one byte here
`@intCast(field.len)` to a `u8` means a name of 256 characters or more crashes the save (in a safe build) instead of
writing. The game's names are short; a real format would use a `u16` length, or check it and return an error.
:::

## Input you can't trust

A binary file is bytes from outside, and reading it means trusting numbers inside it: a count says how many records
follow, a length says how many bytes a name has. A damaged or hostile file can say anything. Reading must survive
that:

```zig
var r: std.Io.Reader = .fixed(data);
const start = r.take(magic.len) catch return error.NotABestFile;
if (!std.mem.eql(u8, start, magic)) return error.NotABestFile;
if (try r.takeInt(u8, .big) > version) return error.NewerBestFile;
const bests = try arena.alloc(Best, try r.takeInt(u16, .big));
for (bests) |*best| best.* = try readRecord(Best, &r, arena);  // cut short: error.EndOfStream
```

- A file that ends early (a count of 2 and one record) fails with `error.EndOfStream` from the reader: no reading past
  the end, ever.
- The count is a `u16`, so it's at most 65535: the biggest allocation a file can ask for is bounded. A `u32` or
  `u64` count from a file, used straight in `alloc`, lets one bad file ask for gigabytes. Check counts and lengths
  against a sane limit before allocating.
- The whole file was read with a limit (`.limited(1 << 20)`), so a huge one is refused up front.

This is the same work a network server does on every message, and the Networking part builds on it.

::: tip Try it
Run a race, then `xxd best.bin` and find the time in it. Change one byte of the magic with a hex editor (or
`printf 'XXXX' | dd of=best.bin conv=notrunc`) and start the game.
:::

## In the game

`best.zig` is new. The format:

<<< @/code/steps/45-binary-file/src/best.zig#format

any struct written and read field by field:

<<< @/code/steps/45-binary-file/src/best.zig#fields

and the file, saved safely as in the last step, and read with every check:

<<< @/code/steps/45-binary-file/src/best.zig#save-load

`playRace` now returns who won and in what time, and after each race the game checks it against the best on that
course:

<<< @/code/steps/45-binary-file/src/main.zig#best-use

```text
a new best on Compile Pass!
```

and next time, before the race:

```text
best on Compile Pass: 21:10 by Flush
```

The game's files (`best.zig` is new):

::: code-group
<<< @/code/steps/45-binary-file/src/main.zig [main.zig]
<<< @/code/steps/45-binary-file/src/best.zig [best.zig]
<<< @/code/steps/45-binary-file/src/save.zig [save.zig]
<<< @/code/steps/45-binary-file/src/course_files.zig [course_files.zig]
<<< @/code/steps/45-binary-file/src/course.zig [course.zig]
<<< @/code/steps/45-binary-file/src/season.zig [season.zig]
<<< @/code/steps/45-binary-file/src/sim.zig [sim.zig]
<<< @/code/steps/45-binary-file/src/race.zig [race.zig]
<<< @/code/steps/45-binary-file/src/loop.zig [loop.zig]
<<< @/code/steps/45-binary-file/src/keys.zig [keys.zig]
<<< @/code/steps/45-binary-file/src/terminal.zig [terminal.zig]
<<< @/code/steps/45-binary-file/src/screen.zig [screen.zig]
<<< @/code/steps/45-binary-file/src/road.zig [road.zig]
<<< @/code/steps/45-binary-file/src/field.zig [field.zig]
<<< @/code/steps/45-binary-file/src/text.zig [text.zig]
<<< @/code/steps/45-binary-file/src/input.zig [input.zig]
<<< @/code/steps/45-binary-file/src/map.zig [map.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/45-binary-file.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/file-io/45-binary-files) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
