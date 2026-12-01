//! The database: the log on disk, and an index in memory saying where each key's value is.

const std = @import("std");
const log = @import("log.zig");
const Io = std.Io;
const Allocator = std.mem.Allocator;

// #region location
/// Where a value is in the log: its first byte, and how many bytes.
pub const Location = struct { offset: u64, len: u32 };
// #endregion location

pub const Db = struct {
    io: Io,
    gpa: Allocator,
    file: Io.File,
    /// Every live key (the index owns a copy of each), and where its value is.
    index: std.StringHashMapUnmanaged(Location) = .empty,
    /// Where the next record goes: the end of the log.
    end: u64 = 0,

    // #region open
    /// Opens (or creates) the log at `path`, and reads it once, start to end, to build the index.
    pub fn open(io: Io, gpa: Allocator, dir: Io.Dir, path: []const u8) !Db {
        const file = try dir.createFile(io, path, .{ .truncate = false, .read = true });
        var db: Db = .{ .io = io, .gpa = gpa, .file = file };
        errdefer db.close();
        var buffer: [4096]u8 = undefined;
        var reader = file.reader(io, &buffer);
        while (try log.next(&reader.interface, gpa)) |record| {
            defer record.deinit(gpa);
            const value_at = db.end + log.header_len + record.key.len;
            try db.remember(record.key, if (record.value) |v| .{ .offset = value_at, .len = @intCast(v.len) } else null);
            db.end = value_at + if (record.value) |v| v.len else 0;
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
        try db.append(key, value);
    }

    pub fn delete(db: *Db, key: []const u8) !void {
        try db.append(key, null);
    }

    // #region append
    /// One record at the end of the log, then the index updated to match.
    fn append(db: *Db, key: []const u8, value: ?[]const u8) !void {
        var record: Io.Writer.Allocating = .init(db.gpa);
        defer record.deinit();
        try log.write(&record.writer, key, value);
        try db.file.writePositionalAll(db.io, record.written(), db.end);
        const value_at = db.end + log.header_len + key.len;
        db.end += record.written().len;
        try db.remember(key, if (value) |v| .{ .offset = value_at, .len = @intCast(v.len) } else null);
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
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv");
        defer db.close();
        try db.put("colour", "blue");
        try db.put("size", "large");
        try db.put("colour", "green");
        try db.delete("size");
    }
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv");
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
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv");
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
