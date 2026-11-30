//! Best times, in a binary file of the game's own: a header that says what the file is, then the records.

const std = @import("std");

// #region format
/// The file: `TTBT` (what it is), a version byte, a big-endian count, then that many records.
pub const best_file = "best.bin";
pub const magic = "TTBT";
pub const version: u8 = 1;

/// The fastest time on a course, and who rode it.
pub const Best = struct { course: []const u8, rider: []const u8, time_s: u32 };
// #endregion format

// #region fields
/// Writes any struct of whole numbers and text, field by field: numbers big-endian, text as a length byte and its
/// bytes. `inline for` repeats the loop body for each field while compiling, so each copy knows its field's type.
fn writeRecord(w: *std.Io.Writer, value: anytype) !void {
    const info = @typeInfo(@TypeOf(value)).@"struct";
    inline for (info.field_names, info.field_types) |name, T| {
        const field = @field(value, name); // the field called `name`, a name known while compiling
        if (T == []const u8) {
            try w.writeInt(u8, @intCast(field.len), .big);
            try w.writeAll(field);
        } else try w.writeInt(T, field, .big);
    }
}

/// Reads what `writeRecord` wrote, into a `T`; text is copied into `arena`.
fn readRecord(comptime T: type, r: *std.Io.Reader, arena: std.mem.Allocator) !T {
    var value: T = undefined;
    const info = @typeInfo(T).@"struct";
    inline for (info.field_names, info.field_types) |name, F| {
        if (F == []const u8) {
            const len = try r.takeInt(u8, .big);
            @field(value, name) = try arena.dupe(u8, try r.take(len));
        } else @field(value, name) = try r.takeInt(F, .big);
    }
    return value;
}
// #endregion fields

// #region save-load
/// Writes the best times, safely (a temporary file, then a rename).
pub fn saveBests(gpa: std.mem.Allocator, io: std.Io, dir: std.Io.Dir, bests: []const Best) !void {
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    const w = &bytes.writer;
    try w.writeAll(magic);
    try w.writeInt(u8, version, .big);
    try w.writeInt(u16, @intCast(bests.len), .big);
    for (bests) |best| try writeRecord(w, best);
    try dir.writeFile(io, .{ .sub_path = best_file ++ ".tmp", .data = bytes.written() });
    try dir.rename(best_file ++ ".tmp", dir, best_file, io);
}

/// The best times on disk (none if there's no file yet), allocated from `arena`.
pub fn loadBests(arena: std.mem.Allocator, io: std.Io, dir: std.Io.Dir) ![]Best {
    const data = dir.readFileAlloc(io, best_file, arena, .limited(1 << 20)) catch |e| switch (e) {
        error.FileNotFound => return &.{},
        else => return e,
    };
    var r: std.Io.Reader = .fixed(data);
    const start = r.take(magic.len) catch return error.NotABestFile;
    if (!std.mem.eql(u8, start, magic)) return error.NotABestFile; // some other file: don't read it as ours
    if (try r.takeInt(u8, .big) > version) return error.NewerBestFile;
    const bests = try arena.alloc(Best, try r.takeInt(u16, .big));
    for (bests) |*best| best.* = try readRecord(Best, &r, arena); // cut short: error.EndOfStream
    return bests;
}
// #endregion save-load

// #region offer
/// `best`, if it's the fastest on its course so far: true if it went in.
pub fn offer(arena: std.mem.Allocator, bests: *std.ArrayList(Best), best: Best) !bool {
    for (bests.items) |*known| {
        if (!std.mem.eql(u8, known.course, best.course)) continue;
        if (best.time_s >= known.time_s) return false;
        known.* = best;
        return true;
    }
    try bests.append(arena, best);
    return true;
}
// #endregion offer

// #region tests
test "best times saved load back the same" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const bests = [_]Best{
        .{ .course = "Compile Pass", .rider = "Flush", .time_s = 1270 },
        .{ .course = "Linker Loop", .rider = "Buffer", .time_s = 1237 },
    };
    try saveBests(std.testing.allocator, io, tmp.dir, &bests);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const loaded = try loadBests(arena.allocator(), io, tmp.dir);
    try std.testing.expectEqualDeep(@as([]const Best, &bests), loaded);
}

test "a file that isn't a best-times file is refused" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try tmp.dir.writeFile(io, .{ .sub_path = best_file, .data = "PNG\x00\x01" });
    try std.testing.expectError(error.NotABestFile, loadBests(arena.allocator(), io, tmp.dir));
    try tmp.dir.writeFile(io, .{ .sub_path = best_file, .data = magic ++ "\x09\x00\x01" });
    try std.testing.expectError(error.NewerBestFile, loadBests(arena.allocator(), io, tmp.dir));
}

test "a file cut short is an error, not garbage" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try tmp.dir.writeFile(io, .{ .sub_path = best_file, .data = magic ++ "\x01\x00\x02\x04Heap" }); // says 2 records, has part of 1
    try std.testing.expectError(error.EndOfStream, loadBests(arena.allocator(), io, tmp.dir));
}

test "a faster time replaces the best, a slower one doesn't" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var bests: std.ArrayList(Best) = .empty;
    try std.testing.expect(try offer(arena.allocator(), &bests, .{ .course = "Loop", .rider = "A", .time_s = 100 }));
    try std.testing.expect(!try offer(arena.allocator(), &bests, .{ .course = "Loop", .rider = "B", .time_s = 120 }));
    try std.testing.expect(try offer(arena.allocator(), &bests, .{ .course = "Loop", .rider = "C", .time_s = 90 }));
    try std.testing.expectEqual(@as(usize, 1), bests.items.len);
    try std.testing.expectEqualStrings("C", bests.items[0].rider);
}
// #endregion tests
