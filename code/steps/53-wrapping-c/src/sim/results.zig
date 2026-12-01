//! Race results in an SQLite database, through the Zig wrapper in db.zig: no C in sight.

const std = @import("std");
const db_api = @import("db.zig");

/// The results database: an SQLite database, opened through the wrapper.
pub const Db = db_api.Db;

// #region result
/// One race's winner and time.
pub const Result = struct { race: u32, course: []const u8, rider: []const u8, time_s: u32 };
// #endregion result

// #region open
/// Opens (or creates) the results database at `path` and makes sure its table exists. Close it with `close`.
pub fn open(path: [:0]const u8) db_api.Error!Db {
    var db = try Db.open(path);
    errdefer db.close() catch {};
    try db.exec(
        \\create table if not exists results (
        \\  race integer not null, course text not null, rider text not null, time_s integer not null
        \\)
    );
    return db;
}

pub fn close(db: *Db) void {
    db.close() catch {}; // every statement here is finalized before its function returns, so this can't be Busy
}
// #endregion open

// #region add
/// Adds one result: the values bound to the placeholders, never pasted into the SQL.
pub fn add(db: Db, result: Result) db_api.Error!void {
    var insert = try db.prepare("insert into results (race, course, rider, time_s) values (?, ?, ?, ?)");
    defer insert.finalize();
    try insert.bindAll(.{ result.race, result.course, result.rider, result.time_s });
    _ = try insert.step();
}
// #endregion add

/// How many results there are.
pub fn count(db: Db) db_api.Error!i64 {
    var select = try db.prepare("select count(*) from results");
    defer select.finalize();
    if (!try select.step()) return error.Sql;
    return select.int(0);
}

// #region tests
test "a result goes in, and comes back out" {
    var db = try open(":memory:");
    defer close(&db);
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
