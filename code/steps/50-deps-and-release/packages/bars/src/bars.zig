//! Text bar charts: a row of `#` as long as a value, scaled to fit a width.

const std = @import("std");

// #region bar
/// A bar for `value`, out of `max`: `width` characters when `value` is `max`, rounded down.
pub fn bar(w: *std.Io.Writer, value: u32, max: u32, width: u32) !void {
    if (max == 0) return;
    const length = @as(u64, value) * width / max; // u64: value * width can overflow a u32
    try w.splatByteAll('#', length);
}
// #endregion bar

// #region tests
test "the biggest value fills the width, the others are scaled to it" {
    var buf: [64]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try bar(&w, 50, 100, 10);
    try std.testing.expectEqualStrings("#####", w.buffered());
    w.end = 0;
    try bar(&w, 100, 100, 10);
    try std.testing.expectEqualStrings("##########", w.buffered());
}

test "a value of zero, or a maximum of zero, draws nothing" {
    var buf: [8]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try bar(&w, 0, 100, 10);
    try bar(&w, 5, 0, 10);
    try std.testing.expectEqualStrings("", w.buffered());
}
// #endregion tests
