//! The pace functions from src/c/pace.c, called from Zig, behind a Zig-shaped API.

const std = @import("std");
const c = @import("c"); // src/c/pace.h, translated into Zig by the build

// #region pace
/// Average speed in km/h. C's `double` is Zig's `f64` and `unsigned` is `c_uint`: the translated header says so.
pub fn paceKmh(metres: f64, seconds: u32) f64 {
    return c.pace_kmh(metres, seconds);
}

/// The pace as text, in `buf`. C writes a 0-terminated string and returns the length it needed; a length that
/// doesn't fit means the text was cut short, which in Zig is an error rather than a quietly wrong answer.
pub fn formatPace(buf: []u8, kmh: f64) error{NoSpaceLeft}![]const u8 {
    const needed = c.format_pace(buf.ptr, buf.len, kmh);
    if (needed < 0 or needed >= buf.len) return error.NoSpaceLeft;
    return buf[0..@intCast(needed)];
}
// #endregion pace

// #region tests
test "pace in km/h: 12.5 km in 21:10 is about 35.4 km/h, and no time is no pace" {
    try std.testing.expectApproxEqAbs(@as(f64, 35.43), paceKmh(12_500, 1270), 0.01);
    try std.testing.expectEqual(@as(f64, 0), paceKmh(12_500, 0));
}

test "a pace as text, and a buffer too small for it" {
    var buf: [16]u8 = undefined;
    try std.testing.expectEqualStrings("35.4 km/h", try formatPace(&buf, 35.43));
    var small: [4]u8 = undefined;
    try std.testing.expectError(error.NoSpaceLeft, formatPace(&small, 35.43));
}
// #endregion tests
