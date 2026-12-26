---
title: "Wrapping a C API"
description: "Check your understanding of result codes as errors, lifetimes across the boundary, defer for C resources and bound parameters."
group: "C libraries"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 53-wrapping-c
competency: "I can compile C code with build.zig and wrap its API safely"
---

# Wrapping a C API

**Read first:** [Wrapping a C API](/guide/c-libraries/53-wrapping-a-c-api) in the Guide. This lesson checks you
understood it.

## Recall

::: quiz Why does Statement.text copy the text into an allocator?
- [ ] SQLite's text isn't 0-terminated
- [x] It belongs to SQLite and is only good until the next step, reset or finalize: a kept slice would point at whatever is there later
- [ ] Zig can't read memory C allocated
- [ ] To convert it to UTF-8

Lifetimes are the hard part of any C boundary: C's types can't say them, so the wrapper must.
:::

::: quiz A rider is named Bobby'); drop table riders; --. Why does the game survive?
- [ ] SQLite rejects names with quotes
- [ ] The wrapper escapes quotes
- [x] The name is bound to a ? as a value, never pasted into the SQL text, so it can't become SQL
- [ ] exec only runs one statement

Data pasted into code is SQL injection. Bound values are the rule; the wrapper's `exec` takes no values at all.
:::

## Predict

```zig
var insert = try db.prepare("insert into results (race, course, rider, time_s) values (?, ?, ?, ?)");
defer insert.finalize();
try insert.bindAll(.{ 1, "Compile Pass", "Heap", @as(f64, 1.5) });
```

::: quiz What happens?
- [ ] 1.5 is bound as a REAL
- [ ] 1.5 is rounded and bound as an integer
- [x] A compile error: a float falls to the text branch, and "expected type '[]const u8', found 'f64'"
- [ ] error.Sql when it runs

`bindAll` picks each C call by the value's type while compiling; a type it doesn't handle can't compile.
:::

## Fix it

`text`, "optimised" to skip the copy:

```zig
pub fn text(stmt: Statement, _: std.mem.Allocator, column: c_int) Error![]const u8 {
    const ptr = c.sqlite3_column_text(stmt.handle, column) orelse return "";
    const len: usize = @intCast(c.sqlite3_column_bytes(stmt.handle, column));
    return ptr[0..len];
}
```

```text
error: 'db.test.text copied out survives the next step' failed:
       ====== expected this output: =========
       first␃

       ======== instead found this: =========
       secon␃
```

::: quiz What happened?
- [ ] The query returned the rows in the wrong order
- [ ] column_bytes was called before column_text
- [x] The slice points into SQLite's buffer, which the next step reused for "second": the text must be copied (gpa.dupe) to outlive it
- [ ] ptr[0..len] cut a byte off

It even kept the old length: five bytes of the new row. That's what "only good until the next step" looks like.
:::

## Build it

### Exercise

Two more methods on `Statement`: `float(column) f64` (`sqlite3_column_double`) and `optionalText(gpa, column)
!?[]u8`, which returns `null` for SQL `NULL` (check `sqlite3_column_type(...) == c.SQLITE_NULL`) instead of `""`. Let
`bindAll` take floats (`sqlite3_bind_double`) and `null` (`sqlite3_bind_null`). Tests first: a float round trip; a
`NULL` comes back as `null`, an empty string as `""`.

```sh
zig build test --summary all
```
