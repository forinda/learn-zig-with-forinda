//! The area under a curve, from thin strips, and what it says about chance.

const std = @import("std");

pub const Function = *const fn (f64) f64;

// #region area
/// The area under a curve between two places, from strips that are all equally wide. Each is as high as the curve in its middle.
/// What's below 0 counts as less than nothing.
pub fn area(function: Function, from: f64, to: f64, strips: usize) f64 {
    const wide = (to - from) / @as(f64, @floatFromInt(strips));
    var sum: f64 = 0;
    for (0..strips) |i| sum += function(from + (@as(f64, @floatFromInt(i)) + 0.5) * wide) * wide;
    return sum;
}

/// The same with the height at each strip's left edge.
pub fn byLeftEdge(function: Function, from: f64, to: f64, strips: usize) f64 {
    const wide = (to - from) / @as(f64, @floatFromInt(strips));
    var sum: f64 = 0;
    for (0..strips) |i| sum += function(from + @as(f64, @floatFromInt(i)) * wide) * wide;
    return sum;
}
// #endregion area

// #region bell
/// How densely chance puts its numbers around x: the normal distribution, around 0 and 1 wide.
pub fn bell(x: f64) f64 {
    return @exp(-x * x / 2) / @sqrt(2 * std.math.pi);
}

/// How likely a number between these two is.
pub fn chance(from: f64, to: f64) f64 {
    return area(bell, from, to, 1000);
}
// #endregion bell

pub fn square(x: f64) f64 {
    return x * x;
}

pub fn cosine(x: f64) f64 {
    return @cos(x);
}

// #region test
test "areas you know from school" {
    try std.testing.expectApproxEqAbs(9, area(square, 0, 3, 1000), 1e-5);
    // From right to left, the strips' width is negative, and so is the area.
    try std.testing.expectApproxEqAbs(-9, area(square, 3, 0, 1000), 1e-5);
    // As much below 0 as above it.
    try std.testing.expectApproxEqAbs(0, area(cosine, 0, 2 * std.math.pi, 1000), 1e-9);
}

test "twice as many strips: half as wrong by the edge, a quarter as wrong by the middle" {
    const edge = (9 - byLeftEdge(square, 0, 3, 100)) / (9 - byLeftEdge(square, 0, 3, 200));
    const middle = (9 - area(square, 0, 3, 100)) / (9 - area(square, 0, 3, 200));
    try std.testing.expectApproxEqAbs(@as(f64, 2), edge, 0.02);
    try std.testing.expectApproxEqAbs(@as(f64, 4), middle, 0.02);
}

test "the area grows as fast as the curve is high" {
    const h = 1e-3;
    for ([_]Function{ square, cosine, bell }) |function| {
        for ([_]f64{ 0.5, 1, 2.5 }) |x| {
            const slope = (area(function, 0, x + h, 1000) - area(function, 0, x - h, 1000)) / (2 * h);
            try std.testing.expectApproxEqAbs(function(x), slope, 1e-5);
        }
    }
}

test "all chances together are 1" {
    try std.testing.expectApproxEqAbs(1, chance(-8, 8), 1e-9);
    try std.testing.expectApproxEqAbs(0.6827, chance(-1, 1), 1e-4);
    try std.testing.expectApproxEqAbs(0.9545, chance(-2, 2), 1e-4);
    try std.testing.expectApproxEqAbs(0.9973, chance(-3, 3), 1e-4);
}
// #endregion test
