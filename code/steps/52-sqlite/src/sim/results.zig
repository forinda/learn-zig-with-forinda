//! Race results in an SQLite database: every C call to SQLite in the game is in this file.

const std = @import("std");
const c = @import("c");

// #region result
/// SQLite's database handle, under a name the rest of the game can use without importing C.
pub const Db = c.sqlite3;

/// One race's winner and time.
pub const Result = struct { race: u32, course: []const u8, rider: []const u8, time_s: u32 };
// #endregion result

// #region open
/// Opens (or creates) the results database at `path` (":memory:" for one that lives only in memory) and makes sure
/// its table exists. Close it with `close`.
pub fn open(path: [:0]const u8) !*c.sqlite3 {
    var db: ?*c.sqlite3 = null;
    const flags = c.SQLITE_OPEN_READWRITE | c.SQLITE_OPEN_CREATE;
    if (c.sqlite3_open_v2(path.ptr, &db, flags, null) != c.SQLITE_OK) {
        _ = c.sqlite3_close(db); // SQLite hands back a handle even when opening fails; it still has to be closed
        return error.CantOpen;
    }
    errdefer _ = c.sqlite3_close(db);
    const schema =
        \\create table if not exists results (
        \\  race integer not null, course text not null, rider text not null, time_s integer not null
        \\)
    ;
    if (c.sqlite3_exec(db, schema, null, null, null) != c.SQLITE_OK) return error.CantOpen;
    return db.?;
}

pub fn close(db: *c.sqlite3) void {
    _ = c.sqlite3_close(db);
}
// #endregion open

// #region add
/// Adds one result. The values are *bound* to the `?` placeholders, never pasted into the SQL text.
pub fn add(db: *c.sqlite3, result: Result) !void {
    var stmt: ?*c.sqlite3_stmt = null;
    const sql = "insert into results (race, course, rider, time_s) values (?, ?, ?, ?)";
    if (c.sqlite3_prepare_v2(db, sql, -1, &stmt, null) != c.SQLITE_OK) return error.Sql;
    defer _ = c.sqlite3_finalize(stmt); // every prepared statement is finalized, on every path
    _ = c.sqlite3_bind_int64(stmt, 1, result.race);
    _ = c.sqlite3_bind_text(stmt, 2, result.course.ptr, @intCast(result.course.len), static);
    _ = c.sqlite3_bind_text(stmt, 3, result.rider.ptr, @intCast(result.rider.len), static);
    _ = c.sqlite3_bind_int64(stmt, 4, result.time_s);
    if (c.sqlite3_step(stmt) != c.SQLITE_DONE) return error.Sql;
}

/// SQLITE_STATIC (null): "this text stays put until the statement is done, don't copy it". True here: the statement
/// is stepped and finalized before `add` returns, while `result`'s slices are still alive. (SQLITE_TRANSIENT, "copy
/// it", is -1 cast to a function pointer: an address arm64 Zig refuses, as it isn't aligned.)
const static: c.sqlite3_destructor_type = null;
// #endregion add

// #region count
/// How many results there are.
pub fn count(db: *c.sqlite3) !i64 {
    var stmt: ?*c.sqlite3_stmt = null;
    if (c.sqlite3_prepare_v2(db, "select count(*) from results", -1, &stmt, null) != c.SQLITE_OK) return error.Sql;
    defer _ = c.sqlite3_finalize(stmt);
    if (c.sqlite3_step(stmt) != c.SQLITE_ROW) return error.Sql;
    return c.sqlite3_column_int64(stmt, 0);
}
// #endregion count

// #region tests
test "a result goes in, and comes back out" {
    const db = try open(":memory:");
    defer close(db);
    try add(db, .{ .race = 1, .course = "Compile Pass", .rider = "Heap", .time_s = 1270 });
    try add(db, .{ .race = 2, .course = "Linker Loop", .rider = "Buffer", .time_s = 1300 });
    try std.testing.expectEqual(@as(i64, 2), try count(db));
}

test "opening something that isn't a database file is an error, not a crash" {
    try std.testing.expectError(error.CantOpen, open("/no/such/folder/tour.db"));
}
test "a file that isn't a database is refused when opened" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    try tmp.dir.writeFile(std.testing.io, .{ .sub_path = "tour.db", .data = "this is not a database, just some text that is long enough" });
    var buf: [256]u8 = undefined;
    const path = try std.mem.printSentinel(&buf, ".zig-cache/tmp/{s}/tour.db", .{tmp.sub_path}, 0);
    try std.testing.expectError(error.CantOpen, open(path));
}
// #endregion tests
