---
title: "Wrapping a C API"
description: "A small Zig API over SQLite's C one: result codes as errors, ownership and lifetimes across the boundary, defer for C resources, binding values with inline for, and why bound values stop SQL injection."
group: "C libraries"
order: 3
step: 53-wrapping-c
---

# Wrapping a C API

The last step called SQLite's C API straight from the game's code. It works, and every call is a small hazard: a
result code to check (or forget), a `[*c]` pointer, a statement to finalize, text that vanishes at the next call. Do
that in ten places and one of them will be wrong.

The usual answer, in any language that uses C, is a **wrapper**: a small layer that speaks C on one side and the
language on the other, so the hazards are dealt with once, in one file. Here that's `src/sim/db.zig`: about 120
lines, plus its tests.

## What a good wrapper does

| C gives you | The wrapper gives you |
|---|---|
| a result code you may ignore | an **error** you must handle (`try`) |
| `?*c.sqlite3`, `?*c.sqlite3_stmt` | `Db` and `Statement`, values with methods |
| text owned by SQLite, gone at the next step | text **copied** into your allocator |
| "call finalize when you're done" | `defer stmt.finalize()` right after `prepare` |
| a message from `sqlite3_errmsg` | the same, as a Zig slice, next to the error |

And nothing else in the game imports `c`. `results.zig`, rewritten on the wrapper, has no C in it at all.

## Result codes become errors

SQLite has dozens of result codes. Callers care about a few: couldn't open, busy, a constraint broken, anything else.
One function maps them:

```zig
fn check(rc: c_int) Error!void {
    return switch (rc & 0xff) {
        c.SQLITE_OK => {},
        c.SQLITE_CANTOPEN, c.SQLITE_NOTADB => error.CantOpen,
        c.SQLITE_BUSY, c.SQLITE_LOCKED => error.Busy,
        c.SQLITE_CONSTRAINT => error.Constraint,
        else => error.Sql,
    };
}
```

(`& 0xff` keeps the main code: SQLite adds "extended" detail in the higher bits.) Every C call goes through
`check`, so a failure can't be quietly ignored: it's an error, and `try` passes it on. An error name is only a name,
so the wrapper also offers SQLite's own message:

```zig
try std.testing.expectError(error.Sql, db.exec("select * from nowhere"));
try std.testing.expectEqualStrings("no such table: nowhere", db.errorMessage());
```

## Who owns what

The hardest part of any C boundary is **lifetimes**: whose memory is this, and how long is it good for? C can't
say it in types. It's in the documentation, and the wrapper has to honour it:

| Value | Owned by | Good until |
|---|---|---|
| text from `sqlite3_column_text` | SQLite | the next `step`, `reset` or `finalize` |
| `sqlite3_errmsg` | SQLite | the next call on that database |
| text you bind with `SQLITE_STATIC` | you | must stay alive until the statement is done |
| the database and statement handles | you (to close / finalize) | until you do |

The first row is the trap. `sqlite3_column_text` returns a pointer into SQLite's own buffer, and SQLite reuses it.
A slice of it kept past the next `step` points at whatever's there now. So `text` copies:

```zig
pub fn text(stmt: Statement, gpa: std.mem.Allocator, column: c_int) Error![]u8 {
    const ptr = c.sqlite3_column_text(stmt.handle, column) orelse return gpa.dupe(u8, ""); // NULL
    const len: usize = @intCast(c.sqlite3_column_bytes(stmt.handle, column));
    return gpa.dupe(u8, ptr[0..len]);
}
```

A test proves it: read the first row's text, step to the second, and check the first is still there. Without the
copy, it isn't. SQLite had reused its buffer for the second row:

```text
====== expected this output: =========
first␃

======== instead found this: =========
secon␃
```

The copy costs an allocation. Correct and slightly slower is the right default; a caller that's careful about
lifetimes could have a borrowing version, documented as such.

## Resources and defer

`prepare` returns a `Statement`; the caller finalizes it. The pattern is the one you know from memory:

```zig
var insert = try db.prepare("insert into results (race, course, rider, time_s) values (?, ?, ?, ?)");
defer insert.finalize();
try insert.bindAll(.{ result.race, result.course, result.rider, result.time_s });
_ = try insert.step();
```

If `bindAll` fails, `defer` still finalizes. SQLite helps you check: `sqlite3_close` refuses (`SQLITE_BUSY`) while
any statement is still open, so `Db.close` returns `error.Busy` and a test can prove nothing leaked:

```zig
try std.testing.expectError(error.Sql, insertBadly(&db)); // fails after prepare
try db.close();                                           // error.Busy if it hadn't finalized
```

## Binding any values: inline for again

`bindAll` takes a tuple and binds each value to the next `?`, with the C call chosen by its type, the same
`inline for` as the binary file in [Part 8](/guide/file-io/45-binary-files):

```zig
inline for (values, 1..) |value, index| {
    const i: c_int = @intCast(index);
    switch (@typeInfo(@TypeOf(value))) {
        .int, .comptime_int => try check(c.sqlite3_bind_int64(stmt.handle, i, value)),
        else => {
            const text_value: []const u8 = value; // a compile error for anything that isn't a string
            try check(c.sqlite3_bind_text(stmt.handle, i, text_value.ptr, @intCast(text_value.len), null));
        },
    }
}
```

The tuple's length and types are known while compiling, so each value gets its own C call, and passing a type that
can't be bound is a compile error rather than a crash.

## Why values are bound: SQL injection

Why not put the values into the SQL text, with a `print`?

```zig
// DON'T: the rider's name becomes part of the SQL
const sql = try std.fmt.allocPrint(gpa, "insert into riders values ('{s}')", .{name});
```

Because the name is input, and input can contain SQL. A rider named `Bobby'); drop table riders; --` turns that into
two statements, the second of which deletes the table. That's **SQL injection**, for decades one of the commonest
security holes there is, and it's always the same mistake: data pasted into code.

A bound value is never SQL. It goes to SQLite separately from the statement, as a value, and whatever it contains
stays a value. The test puts exactly that name in and reads it back, with the table still there:

```zig
try insert.bindAll(.{"Bobby'); drop table riders; --"});
_ = try insert.step();
// select name from riders → "Bobby'); drop table riders; --"
```

The rule has no exceptions worth making: **values are always bound**. The wrapper makes the right way the easy way:
`exec` takes no values at all, so there's nowhere to paste them.

::: tip Try it
Write the "DON'T" version in a test, with the hostile name and `exec`, and see what `select count(*) from
sqlite_master` says afterwards.
:::

## In the game

`src/sim/db.zig`, the wrapper. Errors:

<<< @/code/steps/53-wrapping-c/src/sim/db.zig#errors

the database:

<<< @/code/steps/53-wrapping-c/src/sim/db.zig#db

and statements:

<<< @/code/steps/53-wrapping-c/src/sim/db.zig#statement

`results.zig`, rewritten on it, with no C left:

<<< @/code/steps/53-wrapping-c/src/sim/results.zig#add

The game plays and records exactly as before.

The game's files (`db.zig` is new; `results.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/53-wrapping-c/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/53-wrapping-c/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/53-wrapping-c/src/main.zig [main.zig]
<<< @/code/steps/53-wrapping-c/build.zig [build.zig]
<<< @/code/steps/53-wrapping-c/build.zig.zon [build.zig.zon]
<<< @/code/steps/53-wrapping-c/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/53-wrapping-c/src/c/c.h [c/c.h]
<<< @/code/steps/53-wrapping-c/src/c/pace.h [c/pace.h]
<<< @/code/steps/53-wrapping-c/src/c/pace.c [c/pace.c]
<<< @/code/steps/53-wrapping-c/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/53-wrapping-c/src/stats.zig [stats.zig]
<<< @/code/steps/53-wrapping-c/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/53-wrapping-c/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/53-wrapping-c/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/53-wrapping-c/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/53-wrapping-c/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/53-wrapping-c/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/53-wrapping-c/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/53-wrapping-c/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/53-wrapping-c/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/53-wrapping-c/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/53-wrapping-c/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/53-wrapping-c/src/loop.zig [loop.zig]
<<< @/code/steps/53-wrapping-c/src/keys.zig [keys.zig]
<<< @/code/steps/53-wrapping-c/src/terminal.zig [terminal.zig]
<<< @/code/steps/53-wrapping-c/src/screen.zig [screen.zig]
<<< @/code/steps/53-wrapping-c/src/road.zig [road.zig]
<<< @/code/steps/53-wrapping-c/src/input.zig [input.zig]
<<< @/code/steps/53-wrapping-c/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/53-wrapping-c.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/c-libraries/53-wrapping-a-c-api) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
