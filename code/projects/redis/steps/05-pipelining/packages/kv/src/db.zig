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

// #region lock
/// The log, opened for reading and writing with an exclusive lock: a second program (or a second `open` in this one)
/// gets `error.Locked` instead of two writers interleaving records in one file.
fn lockedFile(io: Io, dir: Io.Dir, path: []const u8, create: bool) !Io.File {
    const file = if (create)
        dir.createFile(io, path, .{ .truncate = false, .read = true, .lock = .exclusive, .lock_nonblocking = true })
    else
        dir.openFile(io, path, .{ .mode = .read_write, .lock = .exclusive, .lock_nonblocking = true });
    return file catch |err| return if (err == error.WouldBlock) error.Locked else err;
}
// #endregion lock

pub const Db = struct {
    io: Io,
    gpa: Allocator,
    file: Io.File,
    dir: Io.Dir,
    /// The log's name in `dir`, and the name compaction writes to first (both the database's own copies).
    path: []const u8,
    tmp_path: []const u8,
    options: Options,
    /// Every live key (the index owns a copy of each), and where its value is.
    index: std.StringHashMapUnmanaged(Location) = .empty,
    /// Where the next record goes: the end of the log.
    end: u64 = 0,
    /// How many bytes at the end of the log were cut off when it was opened: a record a crash left unfinished.
    recovered: u64 = 0,
    /// Held by every public method: tasks in one program can share a `Db`, one change or read at a time.
    mutex: Io.Mutex = .init,

    // #region open
    /// Opens (or creates) the log at `path`, and reads it once, start to end, to build the index. A record that is
    /// cut off or fails its checksum is where the log ends: it and anything after it are cut off the file.
    pub fn open(io: Io, gpa: Allocator, dir: Io.Dir, path: []const u8, options: Options) !Db {
        const tmp_path = try std.fmt.allocPrint(gpa, "{s}.tmp", .{path});
        errdefer gpa.free(tmp_path);
        const own_path = try gpa.dupe(u8, path);
        errdefer gpa.free(own_path);
        // A compaction that crashed before its rename: the log is still whole, so its half-written copy goes.
        dir.deleteFile(io, tmp_path) catch |err| if (err != error.FileNotFound) return err;
        const file = try lockedFile(io, dir, path, true);
        var db: Db = .{ .io = io, .gpa = gpa, .file = file, .dir = dir, .path = own_path, .tmp_path = tmp_path, .options = options };
        errdefer db.closeFile();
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
        db.closeFile();
        db.gpa.free(db.path);
        db.gpa.free(db.tmp_path);
    }

    /// The file and the index, not the names (open's errdefer: the names are freed by their own errdefers).
    fn closeFile(db: *Db) void {
        freeIndex(db.gpa, &db.index);
        db.file.close(db.io);
    }

    fn freeIndex(gpa: Allocator, index: *std.StringHashMapUnmanaged(Location)) void {
        var keys = index.keyIterator();
        while (keys.next()) |key| gpa.free(key.*);
        index.deinit(gpa);
    }

    // #region added
    /// Every live key (added for zedis): the index's own copies, valid until the next change. Hold no lock across
    /// changes while using it.
    pub fn keyIterator(db: *Db) std.StringHashMapUnmanaged(Location).KeyIterator {
        return db.index.keyIterator();
    }

    /// Waits until every change so far is on the disk (added for zedis): for a Db opened with `.sync = false`, this
    /// is how a program chooses when to pay for fsync. The mutex is held only to read which file: the fsync itself
    /// runs without it, so other tasks keep writing while it waits for the disk (an fsync covers what was written
    /// before it started, and doesn't mind writes during it).
    pub fn sync(db: *Db) !void {
        const file = blk: {
            try db.mutex.lock(db.io);
            defer db.mutex.unlock(db.io);
            break :blk db.file;
        };
        // ponytail: compaction replaces `file`; a compact during this fsync would leave it syncing a closed file.
        // zedis compacts only at startup. A library that compacts while running needs a lock compaction takes too.
        try file.sync(db.io);
    }
    // #endregion added

    /// Bytes in the log that no longer count: overwritten values, deleted keys and their tombstones.
    pub fn garbage(db: *const Db) u64 {
        var live: u64 = 0;
        var entries = db.index.iterator();
        while (entries.next()) |e| live += log.header_len + e.key_ptr.len + e.value_ptr.len;
        return db.end - live;
    }

    // #region compact
    /// Rewrites the log with only what's live: every key's current value, once. The new log is written beside the
    /// old one and renamed over it, so a crash at any moment leaves one whole log or the other.
    pub fn compact(db: *Db) !void {
        try db.mutex.lock(db.io);
        defer db.mutex.unlock(db.io);
        var index: std.StringHashMapUnmanaged(Location) = .empty; // the new log's (it shares db.index's keys)
        errdefer index.deinit(db.gpa);
        const end = blk: {
            const tmp = try db.dir.createFile(db.io, db.tmp_path, .{});
            defer tmp.close(db.io);
            const end = try db.copyLive(tmp, &index);
            try tmp.sync(db.io); // the copy is on the disk before it replaces anything
            break :blk end;
        };
        db.file.close(db.io); // Windows can't rename over an open file
        const renamed = db.dir.rename(db.tmp_path, db.dir, db.path, db.io);
        // ponytail: another program could take the lock between the close and here; a lock file beside the log
        // (held the whole time) would close that gap.
        db.file = try lockedFile(db.io, db.dir, db.path, false); // the new log, or the old if the rename failed
        try renamed;
        db.index.deinit(db.gpa); // the keys stay: they're `index`'s now
        db.index = index;
        db.end = end;
    }
    // #endregion compact

    // #region copy-live
    /// Each live key's record written to `to`, and where its value now is put in `index` (which takes the keys).
    fn copyLive(db: *Db, to: Io.File, index: *std.StringHashMapUnmanaged(Location)) !u64 {
        var buffer: [64 * 1024]u8 = undefined;
        var writer = to.writer(db.io, &buffer);
        var end: u64 = 0;
        var entries = db.index.iterator();
        while (entries.next()) |e| {
            const value = (try db.read(db.gpa, e.key_ptr.*)).?;
            defer db.gpa.free(value);
            try log.write(&writer.interface, e.key_ptr.*, value);
            try index.put(db.gpa, e.key_ptr.*, .{ .offset = end + log.header_len + e.key_ptr.len, .len = e.value_ptr.len });
            end += log.header_len + e.key_ptr.len + value.len;
        }
        try writer.interface.flush();
        return end;
    }
    // #endregion copy-live

    // #region get
    /// The value of `key`, or null: one look in the index, one read from the file. The caller frees it.
    pub fn get(db: *Db, gpa: Allocator, key: []const u8) !?[]u8 {
        try db.mutex.lock(db.io);
        defer db.mutex.unlock(db.io);
        return db.read(gpa, key);
    }
    // #endregion get

    fn read(db: *Db, gpa: Allocator, key: []const u8) !?[]u8 {
        const at = db.index.get(key) orelse return null;
        const value = try gpa.alloc(u8, at.len);
        errdefer gpa.free(value);
        if (try db.file.readPositionalAll(db.io, value, at.offset) != at.len) return error.Truncated;
        return value;
    }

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
        try db.mutex.lock(db.io);
        defer db.mutex.unlock(db.io);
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

test "compaction keeps every live value, once, and drops the rest; the result survives reopening" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    {
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
        defer db.close();
        for (0..10) |round| {
            var value: [8]u8 = undefined;
            try db.put("colour", try std.fmt.bufPrint(&value, "v{d}", .{round}));
            try db.put("size", "large");
        }
        try db.delete("size");
        const before = db.end;
        try std.testing.expect(db.garbage() > 0);
        try db.compact();
        try std.testing.expectEqual(@as(u64, 0), db.garbage());
        try std.testing.expect(db.end < before);
        try std.testing.expectEqual(db.end, try db.file.length(io));
        try db.put("weight", "light"); // and it carries on as a log
    }
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    const colour = (try db.get(gpa, "colour")).?;
    defer gpa.free(colour);
    try std.testing.expectEqualStrings("v9", colour);
    try std.testing.expectEqual(@as(?[]u8, null), try db.get(gpa, "size"));
    try std.testing.expectEqual(@as(u32, 2), db.index.count());
}

test "a compaction that crashed before its rename: the old log is used, the copy deleted" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    _ = try threeRecords(io, tmp.dir);
    try tmp.dir.writeFile(io, .{ .sub_path = "data.kv.tmp", .data = "half a copy" });
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    try std.testing.expectEqual(@as(u32, 3), db.index.count());
    try std.testing.expectError(error.FileNotFound, tmp.dir.access(io, "data.kv.tmp", .{}));
}

test "a second open of the same log gets error.Locked; after closing, it opens" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var first: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    try std.testing.expectError(error.Locked, Db.open(io, gpa, tmp.dir, "data.kv", .{ .sync = false }));
    try first.compact(); // still locked after compaction reopens the file
    try std.testing.expectError(error.Locked, Db.open(io, gpa, tmp.dir, "data.kv", .{ .sync = false }));
    first.close();
    var second: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    second.close();
}

fn writeKeys(db: *Db, prefix: []const u8) anyerror!void {
    for (0..200) |i| {
        var key: [16]u8 = undefined;
        try db.put(try std.fmt.bufPrint(&key, "{s}{d}", .{ prefix, i }), "x");
    }
}

test "two tasks writing to one Db at once: every record whole, every key there" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    {
        var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
        defer db.close();
        var a = try io.concurrent(writeKeys, .{ &db, "a" });
        var b = try io.concurrent(writeKeys, .{ &db, "b" });
        try a.await(io);
        try b.await(io);
        try std.testing.expectEqual(@as(u32, 400), db.index.count());
    }
    var db: Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    try std.testing.expectEqual(@as(u64, 0), db.recovered);
    try std.testing.expectEqual(@as(u32, 400), db.index.count());
}

