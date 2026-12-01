//! The database: the log on disk, and an index in memory saying where each key's value is.

const std = @import("std");
const log = @import("log.zig");
const Io = std.Io;
const Allocator = std.mem.Allocator;

// #region location
/// Where a value is in the log: its first byte, and how many bytes.
pub const Location = struct { offset: u64, len: u32 };
// #endregion location

pub const Options = struct {
    /// Wait for each write to reach the disk (`fsync`) before returning. Slower, and a power cut can't lose it.
    sync: bool = true,
};

pub const Db = struct {
    io: Io,
    gpa: Allocator,
    file: Io.File,
    options: Options,
    /// Every live key (the index owns a copy of each), and where its value is.
    index: std.StringHashMapUnmanaged(Location) = .empty,
    /// Where the next record goes: the end of the log.
    end: u64 = 0,
    /// How many bytes at the end of the log were cut off when it was opened: a record a crash left unfinished.
    recovered: u64 = 0,

    // #region open
    /// Opens (or creates) the log at `path`, and reads it once, start to end, to build the index. A record that is
    /// cut off or fails its checksum is where the log ends: it and anything after it are cut off the file.
    pub fn open(io: Io, gpa: Allocator, dir: Io.Dir, path: []const u8, options: Options) !Db {
        const file = try dir.createFile(io, path, .{ .truncate = false, .read = true });
        var db: Db = .{ .io = io, .gpa = gpa, .file = file, .options = options };
        errdefer db.close();
        const size = try file.length(io);
        var buffer: [4096]u8 = undefined;
        var reader = file.reader(io, &buffer);
        while (log.next(&reader.interface, gpa, size - db.end) catch |err| switch (err) {
            error.Truncated, error.BadChecksum => null, // a crash's leftovers: the log ends here
            else => return err,
        }) |record| {
            defer record.deinit(gpa);
            const value_at = db.end + log.header_len + record.key.len;
            try db.remember(record.key, if (record.value) |v| .{ .offset = value_at, .len = @intCast(v.len) } else null);
            db.end = value_at + if (record.value) |v| v.len else 0;
        }
        if (db.end < size) {
            db.recovered = size - db.end;
            try file.setLength(io, db.end); // new records go straight after the last good one
            try file.sync(io);
        }
        return db;
    }
    // #endregion open

    pub fn close(db: *Db) void {
        var keys = db.index.keyIterator();
        while (keys.next()) |key| db.gpa.free(key.*);
        db.index.deinit(db.gpa);
        db.file.close(db.io);
    }

    // #region get
    /// The value of `key`, or null: one look in the index, one read from the file. The caller frees it.
    pub fn get(db: *Db, gpa: Allocator, key: []const u8) !?[]u8 {
        const at = db.index.get(key) orelse return null;
        const value = try gpa.alloc(u8, at.len);
        errdefer gpa.free(value);
        if (try db.file.readPositionalAll(db.io, value, at.offset) != at.len) return error.Truncated;
        return value;
    }
    // #endregion get

    pub fn put(db: *Db, key: []const u8, value: []const u8) !void {
        try db.append(&.{.{ .key = key, .value = value }});
    }

    pub fn delete(db: *Db, key: []const u8) !void {
        try db.append(&.{.{ .key = key, .value = null }});
    }

    // #region batch
    /// Several changes in one write, and one `fsync` for all of them: group commit.
    pub fn putMany(db: *Db, changes: []const log.Record) !void {
        try db.append(changes);
    }
    // #endregion batch

    // #region append
    /// The records at the end of the log in one write, on the disk (if `sync`), then the index updated to match.
    fn append(db: *Db, changes: []const log.Record) !void {
        var records: Io.Writer.Allocating = .init(db.gpa);
        defer records.deinit();
        for (changes) |c| try log.write(&records.writer, c.key, c.value);
        try db.file.writePositionalAll(db.io, records.written(), db.end);
        if (db.options.sync) try db.file.sync(db.io);
        for (changes) |c| {
            const value_at = db.end + log.header_len + c.key.len;
            db.end = value_at + if (c.value) |v| v.len else 0;
            try db.remember(c.key, if (c.value) |v| .{ .offset = value_at, .len = @intCast(v.len) } else null);
        }
    }
    // #endregion append

    /// The index after one record: the key now at `at`, or (null) gone.
    fn remember(db: *Db, key: []const u8, at: ?Location) !void {
        if (at) |location| {
            const entry = try db.index.getOrPut(db.gpa, key);
            if (!entry.found_existing) entry.key_ptr.* = db.gpa.dupe(u8, key) catch |err| {
                db.index.removeByPtr(entry.key_ptr);
                return err;
            };
            entry.value_ptr.* = location;
        } else if (db.index.fetchRemove(key)) |gone| db.gpa.free(gone.key);
    }
};

test "the index finds what the log says, and survives closing and opening again" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    {
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
        defer db.close();
        try db.put("colour", "blue");
        try db.put("size", "large");
        try db.put("colour", "green");
        try db.delete("size");
    }
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    const colour = (try db.get(gpa, "colour")).?;
    defer gpa.free(colour);
    try std.testing.expectEqualStrings("green", colour);
    try std.testing.expectEqual(@as(?[]u8, null), try db.get(gpa, "size"));
    try std.testing.expectEqual(@as(u32, 1), db.index.count());
}

test "the index agrees with reading the whole log, for every key" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    var prng: std.Random.DefaultPrng = .init(1);
    const r = prng.random();
    for (0..500) |_| {
        var key: [8]u8 = undefined;
        const k = std.fmt.bufPrint(&key, "k{d}", .{r.uintLessThan(u8, 40)}) catch unreachable;
        var value: [12]u8 = undefined;
        if (r.uintLessThan(u8, 5) == 0) try db.delete(k) else try db.put(k, std.fmt.bufPrint(&value, "v{d}", .{r.int(u32)}) catch unreachable);
    }
    var buffer: [4096]u8 = undefined;
    for (0..40) |i| {
        var key: [8]u8 = undefined;
        const k = std.fmt.bufPrint(&key, "k{d}", .{i}) catch unreachable;
        var reader = db.file.reader(io, &buffer);
        const scanned = try log.find(&reader.interface, gpa, k);
        defer if (scanned) |s| gpa.free(s);
        const indexed = try db.get(gpa, k);
        defer if (indexed) |s| gpa.free(s);
        try std.testing.expectEqualDeep(scanned, indexed);
    }
}

/// A log of three records, and where the third starts.
fn threeRecords(io: Io, dir: Io.Dir) !u64 {
    var db: Db = try .open(io, std.testing.allocator, dir, "data.kv", .{ .sync = false });
    defer db.close();
    try db.put("colour", "blue");
    try db.put("size", "large");
    const third = db.end;
    try db.put("weight", "heavy");
    return third;
}

// #region test-cut
test "a log cut off anywhere in its last record opens with the records before it" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const third = try threeRecords(io, tmp.dir);
    const whole = try tmp.dir.readFileAlloc(io, "data.kv", gpa, .unlimited);
    defer gpa.free(whole);
    for (third..whole.len) |cut| { // every length from "the third record is gone" to "one byte short"
        try tmp.dir.writeFile(io, .{ .sub_path = "data.kv", .data = whole[0..cut] });
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
        defer db.close();
        try std.testing.expectEqual(@as(u32, 2), db.index.count());
        try std.testing.expectEqual(cut - third, db.recovered);
        try std.testing.expectEqual(third, try db.file.length(io)); // the leftovers are cut off the file
    }
}
// #endregion test-cut

test "a changed bit anywhere in the last record: it's dropped, never read as data" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const third = try threeRecords(io, tmp.dir);
    const whole = try tmp.dir.readFileAlloc(io, "data.kv", gpa, .unlimited);
    defer gpa.free(whole);
    for (third..whole.len) |at| for (0..8) |bit| {
        const damaged = try gpa.dupe(u8, whole);
        defer gpa.free(damaged);
        damaged[at] ^= @as(u8, 1) << @intCast(bit);
        try tmp.dir.writeFile(io, .{ .sub_path = "data.kv", .data = damaged });
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
        defer db.close();
        try std.testing.expectEqual(@as(u32, 2), db.index.count());
        try std.testing.expectEqual(@as(?Location, null), db.index.get("weight"));
    };
}

test "after a recovery, new records follow the last good one and read back" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const third = try threeRecords(io, tmp.dir);
    const whole = try tmp.dir.readFileAlloc(io, "data.kv", gpa, .unlimited);
    defer gpa.free(whole);
    try tmp.dir.writeFile(io, .{ .sub_path = "data.kv", .data = whole[0 .. third + 5] });
    {
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
        defer db.close();
        try db.putMany(&.{ .{ .key = "weight", .value = "light" }, .{ .key = "colour", .value = null } });
    }
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    try std.testing.expectEqual(@as(u64, 0), db.recovered);
    const weight = (try db.get(gpa, "weight")).?;
    defer gpa.free(weight);
    try std.testing.expectEqualStrings("light", weight);
    try std.testing.expectEqual(@as(?[]u8, null), try db.get(gpa, "colour"));
}

