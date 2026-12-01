//! SQLite, wrapped: a small Zig API over the C one. Result codes become errors, text is copied out before SQLite
//! frees it, statements are values with methods, and nothing outside this file touches a C pointer.

const std = @import("std");
const c = @import("c");

// #region errors
/// What can go wrong, as Zig errors. SQLite has dozens of result codes; these are the ones worth telling apart here.
pub const Error = error{ CantOpen, Busy, Constraint, Sql, OutOfMemory };

/// A result code as an error (or nothing, for SQLITE_OK). `& 0xff` drops SQLite's "extended" detail bits.
fn check(rc: c_int) Error!void {
    return switch (rc & 0xff) {
        c.SQLITE_OK => {},
        c.SQLITE_CANTOPEN, c.SQLITE_NOTADB => error.CantOpen,
        c.SQLITE_BUSY, c.SQLITE_LOCKED => error.Busy,
        c.SQLITE_CONSTRAINT => error.Constraint,
        c.SQLITE_NOMEM => error.OutOfMemory,
        else => error.Sql,
    };
}
// #endregion errors

// #region db
/// An open database.
pub const Db = struct {
    handle: *c.sqlite3,

    /// Opens or creates the database at `path` (":memory:": one that lives only in memory).
    pub fn open(path: [:0]const u8) Error!Db {
        var handle: ?*c.sqlite3 = null;
        const rc = c.sqlite3_open_v2(path.ptr, &handle, c.SQLITE_OPEN_READWRITE | c.SQLITE_OPEN_CREATE, null);
        errdefer _ = c.sqlite3_close(handle); // a handle comes back even on failure, and must be closed
        try check(rc);
        return .{ .handle = handle.? };
    }

    /// Closes it: error.Busy if a statement is still open (a bug: every statement must be finalized first).
    pub fn close(db: *Db) Error!void {
        try check(c.sqlite3_close(db.handle));
        db.* = undefined;
    }

    /// Runs SQL that returns no rows (several statements are fine). Values never go in here: see `prepare`.
    pub fn exec(db: Db, sql: [:0]const u8) Error!void {
        try check(c.sqlite3_exec(db.handle, sql.ptr, null, null, null));
    }

    /// A statement with `?` placeholders, to bind values to and step through. `finalize` it when done.
    pub fn prepare(db: Db, sql: [:0]const u8) Error!Statement {
        var handle: ?*c.sqlite3_stmt = null;
        try check(c.sqlite3_prepare_v2(db.handle, sql.ptr, @intCast(sql.len + 1), &handle, null));
        return .{ .handle = handle orelse return error.Sql }; // null: the SQL was only a comment
    }

    /// SQLite's message for the last error. Owned by SQLite: good until the next call on this database.
    pub fn errorMessage(db: Db) []const u8 {
        return std.mem.span(c.sqlite3_errmsg(db.handle));
    }
};
// #endregion db

// #region statement
/// A prepared statement.
pub const Statement = struct {
    handle: *c.sqlite3_stmt,

    pub fn finalize(stmt: *Statement) void {
        _ = c.sqlite3_finalize(stmt.handle);
        stmt.* = undefined;
    }

    /// Binds each value of a tuple to the placeholders in order: integers as integers, anything that's a string as
    /// text. Text is bound without copying (SQLITE_STATIC): it must stay alive until the statement is stepped.
    pub fn bindAll(stmt: Statement, values: anytype) Error!void {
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
    }

    /// Runs the statement to its next row: true if there is one (read it with `int` and `text`), false when done.
    pub fn step(stmt: Statement) Error!bool {
        const rc = c.sqlite3_step(stmt.handle);
        if (rc == c.SQLITE_ROW) return true;
        if (rc == c.SQLITE_DONE) return false;
        try check(rc);
        return error.Sql;
    }

    /// Back to the start, to run again with new values.
    pub fn reset(stmt: Statement) void {
        _ = c.sqlite3_reset(stmt.handle);
        _ = c.sqlite3_clear_bindings(stmt.handle);
    }

    pub fn int(stmt: Statement, column: c_int) i64 {
        return c.sqlite3_column_int64(stmt.handle, column);
    }

    /// The text in `column`, **copied** into `gpa`: SQLite's own copy is gone at the next step, reset or finalize.
    pub fn text(stmt: Statement, gpa: std.mem.Allocator, column: c_int) Error![]u8 {
        const ptr = c.sqlite3_column_text(stmt.handle, column) orelse return gpa.dupe(u8, ""); // NULL
        const len: usize = @intCast(c.sqlite3_column_bytes(stmt.handle, column)); // after column_text, as SQLite says
        return gpa.dupe(u8, ptr[0..len]);
    }
};
// #endregion statement

// #region tests
test "rows go in with bound values and come out, the text copied" {
    const gpa = std.testing.allocator; // fails the test on a leak
    var db = try Db.open(":memory:");
    defer db.close() catch {};
    try db.exec("create table riders (name text, wins integer)");
    var insert = try db.prepare("insert into riders values (?, ?)");
    defer insert.finalize();
    try insert.bindAll(.{ "Heap", 3 });
    try std.testing.expect(!try insert.step());
    var select = try db.prepare("select name, wins from riders");
    defer select.finalize();
    try std.testing.expect(try select.step());
    const name = try select.text(gpa, 0);
    defer gpa.free(name);
    try std.testing.expectEqualStrings("Heap", name);
    try std.testing.expectEqual(@as(i64, 3), select.int(1));
}

test "a hostile name is only a name: bound values are never SQL" {
    const gpa = std.testing.allocator;
    var db = try Db.open(":memory:");
    defer db.close() catch {};
    try db.exec("create table riders (name text)");
    var insert = try db.prepare("insert into riders values (?)");
    defer insert.finalize();
    try insert.bindAll(.{"Bobby'); drop table riders; --"});
    _ = try insert.step();
    var select = try db.prepare("select name from riders"); // the table is still there
    defer select.finalize();
    try std.testing.expect(try select.step());
    const name = try select.text(gpa, 0);
    defer gpa.free(name);
    try std.testing.expectEqualStrings("Bobby'); drop table riders; --", name);
}

test "an error says what SQLite said" {
    var db = try Db.open(":memory:");
    defer db.close() catch {};
    try std.testing.expectError(error.Sql, db.exec("select * from nowhere"));
    try std.testing.expectEqualStrings("no such table: nowhere", db.errorMessage());
}

test "text copied out survives the next step" {
    const gpa = std.testing.allocator;
    var db = try Db.open(":memory:");
    defer db.close() catch {};
    try db.exec("create table t (s text); insert into t values ('first'), ('second')");
    var select = try db.prepare("select s from t order by s");
    defer select.finalize();
    _ = try select.step();
    const first = try select.text(gpa, 0);
    defer gpa.free(first);
    _ = try select.step(); // SQLite's own copy of "first" is gone now; ours isn't
    try std.testing.expectEqualStrings("first", first);
}

test "a statement that fails is still finalized, so the database closes" {
    var db = try Db.open(":memory:");
    try db.exec("create table t (n integer)");
    try std.testing.expectError(error.Sql, insertBadly(&db));
    try db.close(); // error.Busy if a statement had been left open
}

fn insertBadly(db: *Db) !void {
    var insert = try db.prepare("insert into t values (?)");
    defer insert.finalize();
    try insert.bindAll(.{ 1, 2 }); // two values for one placeholder: SQLITE_RANGE
}
// #endregion tests
