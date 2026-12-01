//! Race results in an SQLite database, through the Zig wrapper in db.zig: no C in sight.

const std = @import("std");
const db_api = @import("db.zig");

/// The results database: an SQLite database, opened through the wrapper.
pub const Db = db_api.Db;

/// One race's winner and time.
pub const Result = struct { race: u32, course: []const u8, rider: []const u8, time_s: u32 };

/// The database's layout version, kept in SQLite's `user_version`. 1: the results table (step 52). 2: an index for
/// the leaderboard, and the day of each race.
pub const schema_version = 2;

/// Opens (or creates) the results database at `path`, bringing an older layout up to date, one version at a time, in
/// one transaction: either the whole upgrade happens or none of it does. A newer layout is refused.
pub fn open(path: [:0]const u8) (db_api.Error || error{NewerDatabase})!Db {
    var db = try Db.open(path);
    errdefer db.close() catch {};
    var version = try userVersion(db);
    if (version > schema_version) return error.NewerDatabase; // made by a newer game: don't guess
    if (version == schema_version) return db;
    try db.exec("begin");
    errdefer db.exec("rollback") catch {};
    if (version == 0) { // a new file, or one from before versions: the table as step 52 made it
        try db.exec(
            \\create table if not exists results (
            \\  race integer not null, course text not null, rider text not null, time_s integer not null
            \\)
        );
        version = 1;
    }
    if (version == 1) {
        try db.exec(
            \\alter table results add column day text;
            \\create index results_by_course on results (course, time_s);
        );
    }
    try db.exec(std.fmt.comptimePrint("pragma user_version = {d}; commit", .{schema_version}));
    return db;
}

/// The layout version stored in the file (0 for a new one).
pub fn userVersion(db: Db) db_api.Error!i64 {
    var select = try db.prepare("pragma user_version");
    defer select.finalize();
    if (!try select.step()) return error.Sql;
    return select.int(0);
}

pub fn close(db: *Db) void {
    db.close() catch {}; // every statement here is finalized before its function returns, so this can't be Busy
}

/// Adds one result: the values bound to the placeholders, never pasted into the SQL.
pub fn add(db: Db, result: Result) db_api.Error!void {
    var insert = try db.prepare("insert into results (race, course, rider, time_s, day) values (?, ?, ?, ?, date('now'))");
    defer insert.finalize();
    try insert.bindAll(.{ result.race, result.course, result.rider, result.time_s });
    _ = try insert.step();
}

/// A rider and a time: a row of a leaderboard.
pub const Time = struct { rider: []const u8, time_s: u32 };

/// The `limit` fastest times on `course`, fastest first. Text is allocated from `arena`.
pub fn fastest(db: Db, arena: std.mem.Allocator, course: []const u8, limit: u32) ![]Time {
    var select = try db.prepare("select rider, time_s from results where course = ? order by time_s limit ?");
    defer select.finalize();
    try select.bindAll(.{ course, limit });
    var rows: std.ArrayList(Time) = .empty;
    while (try select.step()) {
        try rows.append(arena, .{ .rider = try select.text(arena, 0), .time_s = @intCast(select.int(1)) });
    }
    return rows.items;
}

pub const Wins = struct { rider: []const u8, wins: u32 };

/// How many races each rider has won, most first (then by name).
pub fn winsPerRider(db: Db, arena: std.mem.Allocator) ![]Wins {
    var select = try db.prepare("select rider, count(*) as wins from results group by rider order by wins desc, rider");
    defer select.finalize();
    var rows: std.ArrayList(Wins) = .empty;
    while (try select.step()) {
        try rows.append(arena, .{ .rider = try select.text(arena, 0), .wins = @intCast(select.int(1)) });
    }
    return rows.items;
}

pub const CourseBest = struct { course: []const u8, time_s: u32 };

/// `rider`'s best time on each course they've won, by course name.
pub fn personalBests(db: Db, arena: std.mem.Allocator, rider: []const u8) ![]CourseBest {
    var select = try db.prepare("select course, min(time_s) from results where rider = ? group by course order by course");
    defer select.finalize();
    try select.bindAll(.{rider});
    var rows: std.ArrayList(CourseBest) = .empty;
    while (try select.step()) {
        try rows.append(arena, .{ .course = try select.text(arena, 0), .time_s = @intCast(select.int(1)) });
    }
    return rows.items;
}

/// Every course with a result, by name.
pub fn courses(db: Db, arena: std.mem.Allocator) ![]const []const u8 {
    var select = try db.prepare("select distinct course from results order by course");
    defer select.finalize();
    var rows: std.ArrayList([]const u8) = .empty;
    while (try select.step()) try rows.append(arena, try select.text(arena, 0));
    return rows.items;
}

/// How many results there are.
pub fn count(db: Db) db_api.Error!i64 {
    var select = try db.prepare("select count(*) from results");
    defer select.finalize();
    if (!try select.step()) return error.Sql;
    return select.int(0);
}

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

fn sample(db: Db) !void {
    const rows = [_]Result{
        .{ .race = 1, .course = "Compile Pass", .rider = "Heap", .time_s = 1270 },
        .{ .race = 2, .course = "Compile Pass", .rider = "Flush", .time_s = 1290 },
        .{ .race = 3, .course = "Compile Pass", .rider = "Heap", .time_s = 1250 },
        .{ .race = 4, .course = "Linker Loop", .rider = "Heap", .time_s = 1300 },
        .{ .race = 5, .course = "Compile Pass", .rider = "Buffer", .time_s = 1310 },
    };
    for (rows) |row| try add(db, row);
}

test "the fastest times on a course, fastest first, as many as asked for" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var db = try open(":memory:");
    defer close(&db);
    try sample(db);
    const top = try fastest(db, arena.allocator(), "Compile Pass", 3);
    try std.testing.expectEqual(@as(usize, 3), top.len);
    try std.testing.expectEqualStrings("Heap", top[0].rider);
    try std.testing.expectEqual(@as(u32, 1250), top[0].time_s);
    try std.testing.expectEqualStrings("Flush", top[2].rider);
}

test "wins per rider, most first" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var db = try open(":memory:");
    defer close(&db);
    try sample(db);
    const wins = try winsPerRider(db, arena.allocator());
    try std.testing.expectEqualStrings("Heap", wins[0].rider);
    try std.testing.expectEqual(@as(u32, 3), wins[0].wins);
    try std.testing.expectEqual(@as(usize, 3), wins.len);
}

test "every course with a result, once each, by name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var db = try open(":memory:");
    defer close(&db);
    try sample(db);
    const names = try courses(db, arena.allocator());
    try std.testing.expectEqual(@as(usize, 2), names.len);
    try std.testing.expectEqualStrings("Linker Loop", names[1]);
}

test "a rider's best on each course" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var db = try open(":memory:");
    defer close(&db);
    try sample(db);
    const bests = try personalBests(db, arena.allocator(), "Heap");
    try std.testing.expectEqual(@as(usize, 2), bests.len);
    try std.testing.expectEqualStrings("Compile Pass", bests[0].course);
    try std.testing.expectEqual(@as(u32, 1250), bests[0].time_s);
}

test "a version-1 database is upgraded, a newer one refused" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [256]u8 = undefined;
    const path = try std.mem.printSentinel(&buf, ".zig-cache/tmp/{s}/tour.db", .{tmp.sub_path}, 0);
    {
        var old = try Db.open(path); // a database as step 53 made it: the table, no version
        defer old.close() catch {};
        try old.exec("create table results (race integer not null, course text not null, rider text not null, time_s integer not null); insert into results values (1, 'Compile Pass', 'Heap', 1270)");
    }
    var db = try open(path);
    try std.testing.expectEqual(@as(i64, schema_version), try userVersion(db));
    try std.testing.expectEqual(@as(i64, 1), try count(db)); // the old result is still there
    try db.exec("pragma user_version = 99");
    close(&db);
    try std.testing.expectError(error.NewerDatabase, open(path));
}
