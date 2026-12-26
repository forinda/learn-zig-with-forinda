//! All numbers that a long job has given, in a room that never grows.

const std = @import("std");

// #region record
pub const Record = struct {
    /// Each one is the average of `each` numbers.
    numbers: [size]f32 = undefined,
    len: usize = 0,
    each: usize = 1,
    /// Those that aren't enough for an average yet.
    sum: f32 = 0,
    waiting: usize = 0,
    /// How many have come in, and the newest one.
    count: usize = 0,
    last: ?f32 = null,

    const size = 256;

    pub fn push(record: *Record, number: f32) void {
        record.count += 1;
        record.last = number;
        // "Not a number" and infinite: there's no place for them on a chart.
        if (!std.math.isFinite(number)) return;
        record.sum += number;
        record.waiting += 1;
        if (record.waiting < record.each) return;
        record.numbers[record.len] = record.sum / @as(f32, @floatFromInt(record.each));
        record.len += 1;
        record.sum = 0;
        record.waiting = 0;
        if (record.len < size) return;
        // Full. Two and two become one, so there's room for just as many again.
        for (0..size / 2) |i| record.numbers[i] = (record.numbers[2 * i] + record.numbers[2 * i + 1]) / 2;
        record.len = size / 2;
        record.each *= 2;
    }

    pub fn all(record: *const Record) []const f32 {
        return record.numbers[0..record.len];
    }
};
// #endregion record

// #region test
test "ten thousand numbers in 256 places, and the whole story is still there" {
    var record: Record = .{};
    for (0..10_000) |i| record.push(@floatFromInt(i));
    try std.testing.expectEqual(10_000, record.count);
    try std.testing.expectEqual(64, record.each);
    // The first is the average of 0 to 63, and each next one is 64 more.
    for (record.all(), 0..) |number, i| try std.testing.expectEqual(31.5 + 64 * @as(f32, @floatFromInt(i)), number);
    try std.testing.expectEqual(10_000 / 64, record.len);
}

test "a number that isn't one is counted, but not drawn" {
    var record: Record = .{};
    record.push(1);
    record.push(std.math.nan(f32));
    try std.testing.expectEqual(1, record.len);
    try std.testing.expectEqual(2, record.count);
    try std.testing.expect(std.math.isNan(record.last.?));
}
// #endregion test
