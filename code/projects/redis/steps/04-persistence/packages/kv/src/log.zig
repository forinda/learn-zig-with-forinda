//! The log: every change to the database, one record after another, in a file that only ever grows.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Reader = std.Io.Reader;
const Writer = std.Io.Writer;

// #region format
/// A record on disk, all numbers little-endian:
///
///     crc32 (4 bytes) | key length (4) | value length (4) | key | value
///
/// The checksum covers everything after it. A value length of `tombstone` means the key was deleted, and no value
/// bytes follow.
pub const header_len = 12;
pub const tombstone = std.math.maxInt(u32);
// #endregion format

/// One record: a key and its value, or a null value when the key was deleted.
pub const Record = struct {
    key: []const u8,
    value: ?[]const u8,

    pub fn deinit(record: Record, gpa: Allocator) void {
        gpa.free(record.key);
        if (record.value) |v| gpa.free(v);
    }
};

/// The checksum of a record: its header after the checksum itself, then its key and value.
fn checksum(header: *const [header_len]u8, key: []const u8, value: ?[]const u8) u32 {
    var crc: std.hash.Crc32 = .init();
    crc.update(header[4..]);
    crc.update(key);
    if (value) |v| crc.update(v);
    return crc.final();
}

// #region write
/// Writes one record: `value` null for a deletion.
pub fn write(w: *Writer, key: []const u8, value: ?[]const u8) !void {
    if (key.len >= tombstone or (value != null and value.?.len >= tombstone)) return error.TooLong;
    var header: [header_len]u8 = undefined;
    std.mem.writeInt(u32, header[4..8], @intCast(key.len), .little);
    std.mem.writeInt(u32, header[8..12], if (value) |v| @intCast(v.len) else tombstone, .little);
    std.mem.writeInt(u32, header[0..4], checksum(&header, key, value), .little);
    try w.writeAll(&header);
    try w.writeAll(key);
    if (value) |v| try w.writeAll(v);
}
// #endregion write

// #region next
/// The next record, or null at the end of the log. Its key and value are the caller's to free (`Record.deinit`).
/// `room` is how many bytes are left in the log: a record that says it's longer was cut off, or its header is
/// damaged, and either way its lengths can't be trusted (a damaged length could ask for gigabytes).
pub fn next(r: *Reader, gpa: Allocator, room: u64) !?Record {
    _ = r.peekByte() catch |err| return if (err == error.EndOfStream) null else err;
    // A copy: the reader's buffer is reused by the reads below.
    const header = (r.takeArray(header_len) catch |err| return if (err == error.EndOfStream) error.Truncated else err).*;
    const key_len = std.mem.readInt(u32, header[4..8], .little);
    const value_len = std.mem.readInt(u32, header[8..12], .little);
    if (header_len + @as(u64, key_len) + (if (value_len == tombstone) 0 else value_len) > room) return error.Truncated;
    const key = try readBytes(r, gpa, key_len);
    errdefer gpa.free(key);
    const value = if (value_len == tombstone) null else try readBytes(r, gpa, value_len);
    errdefer if (value) |v| gpa.free(v);
    if (checksum(&header, key, value) != std.mem.readInt(u32, header[0..4], .little)) return error.BadChecksum;
    return .{ .key = key, .value = value };
}
// #endregion next

fn readBytes(r: *Reader, gpa: Allocator, len: u32) ![]u8 {
    return r.readAllocAll(gpa, len) catch |err| return if (err == error.EndOfStream) error.Truncated else err;
}

// #region find
/// The value of `key`, read from the whole log: the last record for a key is the one that counts. Null when the key
/// was never set, or was deleted last. The value is the caller's to free.
pub fn find(r: *Reader, gpa: Allocator, key: []const u8) !?[]u8 {
    var found: ?[]u8 = null;
    errdefer if (found) |f| gpa.free(f);
    while (try next(r, gpa, std.math.maxInt(u64))) |record| {
        defer record.deinit(gpa);
        if (!std.mem.eql(u8, record.key, key)) continue;
        if (found) |f| gpa.free(f);
        found = if (record.value) |v| try gpa.dupe(u8, v) else null;
    }
    return found;
}
// #endregion find

test "one record, byte by byte" {
    var out: Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try write(&out.writer, "colour", "blue");
    const bytes = out.written();
    try std.testing.expectEqual(@as(usize, header_len + 6 + 4), bytes.len);
    try std.testing.expectEqualSlices(u8, &.{ 6, 0, 0, 0 }, bytes[4..8]); // the key's length, little-endian
    try std.testing.expectEqualSlices(u8, &.{ 4, 0, 0, 0 }, bytes[8..12]); // the value's
    try std.testing.expectEqualStrings("colourblue", bytes[12..]);
}

test "records read back as they were written, deletions included" {
    const gpa = std.testing.allocator;
    var out: Writer.Allocating = .init(gpa);
    defer out.deinit();
    try write(&out.writer, "colour", "blue");
    try write(&out.writer, "colour", null);
    var in: Reader = .fixed(out.written());
    const first = (try next(&in, gpa, std.math.maxInt(u64))).?;
    defer first.deinit(gpa);
    try std.testing.expectEqualStrings("blue", first.value.?);
    const second = (try next(&in, gpa, std.math.maxInt(u64))).?;
    defer second.deinit(gpa);
    try std.testing.expectEqual(@as(?[]const u8, null), second.value);
    try std.testing.expectEqual(@as(?Record, null), try next(&in, gpa, std.math.maxInt(u64)));
}

test "the last record for a key wins; a deletion hides what came before" {
    const gpa = std.testing.allocator;
    var out: Writer.Allocating = .init(gpa);
    defer out.deinit();
    try write(&out.writer, "colour", "blue");
    try write(&out.writer, "size", "large");
    try write(&out.writer, "colour", "green");
    var in: Reader = .fixed(out.written());
    const colour = (try find(&in, gpa, "colour")).?;
    defer gpa.free(colour);
    try std.testing.expectEqualStrings("green", colour);
    try write(&out.writer, "colour", null);
    in = .fixed(out.written());
    try std.testing.expectEqual(@as(?[]u8, null), try find(&in, gpa, "colour"));
    in = .fixed(out.written());
    try std.testing.expectEqual(@as(?[]u8, null), try find(&in, gpa, "weight"));
}

test "a changed byte fails the checksum; a cut record is truncated" {
    const gpa = std.testing.allocator;
    var out: Writer.Allocating = .init(gpa);
    defer out.deinit();
    try write(&out.writer, "colour", "blue");
    const bytes = out.written();
    bytes[bytes.len - 1] ^= 1; // "blud"
    var in: Reader = .fixed(bytes);
    try std.testing.expectError(error.BadChecksum, next(&in, gpa, std.math.maxInt(u64)));
    in = .fixed(bytes[0 .. bytes.len - 2]);
    try std.testing.expectError(error.Truncated, next(&in, gpa, std.math.maxInt(u64)));
    in = .fixed(bytes);
    try std.testing.expectError(error.Truncated, next(&in, gpa, bytes.len - 1)); // longer than the room left
}
