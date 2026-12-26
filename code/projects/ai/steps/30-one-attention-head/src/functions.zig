//! The four functions that the rest of the path is built from: a line, a square, e to the power of x, and its way back.

const std = @import("std");

// #region line
/// A straight line. `w` is how much y changes when x goes up by 1, and `b` is y when x is 0.
pub fn line(x: f64, w: f64, b: f64) f64 {
    return w * x + b;
}

pub fn square(x: f64) f64 {
    return x * x;
}
// #endregion line

// #region grow
/// What 1 has become after growing by all of itself for a time `x`, with the growth added in so many equal parts.
pub fn grow(x: f64, parts: u32) f64 {
    const part = x / @as(f64, @floatFromInt(parts));
    var amount: f64 = 1;
    for (0..parts) |_| amount += amount * part;
    return amount;
}
// #endregion grow

// #region ln
/// The power that e needs to become `x`, found by trying: look in the middle, and keep the half it must be in.
/// There's none for 0 and below, so the answer is "not a number".
pub fn ln(x: f64) f64 {
    if (!(x > 0)) return std.math.nan(f64);
    var low: f64 = -746; // e to this is 0 in an f64,
    var high: f64 = 746; // and to this, more than an f64 holds
    for (0..64) |_| {
        const middle = (low + high) / 2;
        if (@exp(middle) < x) low = middle else high = middle;
    }
    return high;
}
// #endregion ln

// #region test
test "a line: one step right is w up, wherever you are" {
    for ([_]f64{ -3, 0, 0.5, 100 }) |x| try std.testing.expectApproxEqAbs(2, line(x + 1, 2, 1) - line(x, 2, 1), 1e-12);
    try std.testing.expectEqual(1, line(0, 2, 1));
}

test "growing in more and more parts gets closer to e" {
    try std.testing.expectEqual(2, grow(1, 1));
    try std.testing.expectEqual(2.25, grow(1, 2));
    var before: f64 = 1;
    for ([_]u32{ 1, 2, 4, 12, 365, 10_000 }) |parts| {
        const off = std.math.e - grow(1, parts);
        try std.testing.expect(off > 0 and off < before);
        before = off;
    }
    try std.testing.expectApproxEqAbs(std.math.e, grow(1, 1_000_000), 1e-5);
    try std.testing.expectApproxEqAbs(@as(f64, @exp(-2.0)), grow(-2, 1_000_000), 1e-5);
}

test "ln undoes e to the power of x, and the other way round" {
    var x: f64 = -20;
    while (x <= 20) : (x += 0.25) {
        try std.testing.expectApproxEqAbs(x, ln(@exp(x)), 1e-9);
        try std.testing.expectApproxEqRel(@exp(x), @exp(ln(@exp(x))), 1e-9);
        try std.testing.expectApproxEqAbs(@log(@exp(x)), ln(@exp(x)), 1e-9);
    }
}

test "adding before is multiplying after, and ln turns it back" {
    try std.testing.expectApproxEqRel(@as(f64, @exp(5.0)), @exp(2.0) * @exp(3.0), 1e-12);
    try std.testing.expectApproxEqAbs(ln(6) + ln(7), ln(42), 1e-9);
}

test "there's no ln of 0 and below" {
    for ([_]f64{ 0, -1, std.math.nan(f64) }) |x| try std.testing.expect(std.math.isNan(ln(x)));
}
// #endregion test
