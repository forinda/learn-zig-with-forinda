//! Easing: going from one value to another, and how it feels on the way.

const std = @import("std");
const vector = @import("vector.zig");
const Point = @import("geometry.zig").Point;

// #region mix
/// Part `t` of the way from `a` to `b`: 0 is `a`, 1 is `b`, and 0.5 is halfway.
pub fn mix(a: f32, b: f32, t: f32) f32 {
    return a + (b - a) * t;
}

/// The same for a point.
pub fn mixPoints(a: Point, b: Point, t: f32) Point {
    return .{ .x = mix(a.x, b.x, t), .y = mix(a.y, b.y, t) };
}
// #endregion mix

// #region curves
/// Each of these bends time: 0 stays 0 and 1 stays 1, and what's between changes.
pub const Curve = enum {
    even,
    gentle_start,
    gentle_end,
    smooth,
    overshoot,

    pub fn at(curve: Curve, t: f32) f32 {
        const left = 1 - t;
        return switch (curve) {
            .even => t,
            .gentle_start => t * t * t,
            .gentle_end => 1 - left * left * left,
            .smooth => t * t * (3 - 2 * t),
            .overshoot => 1 - left * left * (2.7 * left - 1.7),
        };
    }
};
// #endregion curves

// #region approach
/// Which part of the way to go in `seconds`, if half of what's left takes `half` seconds. For a goal that moves.
pub fn approach(seconds: f32, half: f32) f32 {
    return 1 - std.math.exp2(-seconds / half);
}
// #endregion approach

// #region bend
/// A bent path from `a` to `b`. It leaves in the direction of `handle`, and arrives from there.
pub fn bend(a: Point, handle: Point, b: Point, t: f32) Point {
    return mixPoints(mixPoints(a, handle, t), mixPoints(handle, b, t), t);
}
// #endregion bend

// #region test
const curves = std.enums.values(Curve);

test "mix: the ends, the middle, and a start that isn't 0" {
    try std.testing.expectEqual(10, mix(10, 30, 0));
    try std.testing.expectEqual(20, mix(10, 30, 0.5));
    try std.testing.expectEqual(30, mix(10, 30, 1));
}

test "every curve starts at 0 and ends at 1" {
    for (curves) |curve| {
        try std.testing.expectApproxEqAbs(0, curve.at(0), 0.0001);
        try std.testing.expectApproxEqAbs(1, curve.at(1), 0.0001);
    }
}

test "smooth stands still at both ends, and only overshoot goes too far" {
    try std.testing.expect(Curve.smooth.at(0.01) < 0.001);
    try std.testing.expect(Curve.smooth.at(0.99) > 0.999);
    for (curves) |curve| {
        var most: f32 = 0;
        for (0..101) |i| most = @max(most, curve.at(@as(f32, @floatFromInt(i)) / 100));
        try std.testing.expectEqual(curve == .overshoot, most > 1.0001);
    }
}

test "approach: the same after a second, whatever the frame rate" {
    for ([_]usize{ 1, 20, 144 }) |rate| {
        var here: f32 = 0;
        for (0..rate) |_| here = mix(here, 100, approach(1 / @as(f32, @floatFromInt(rate)), 0.5));
        try std.testing.expectApproxEqAbs(75, here, 0.01); // two halves of half a second
    }
}

test "a bent path starts at a, ends at b, and only comes near the handle" {
    const a: Point = .{ .x = 0, .y = 0 };
    const handle: Point = .{ .x = 2, .y = 4 };
    const b: Point = .{ .x = 4, .y = 0 };
    try std.testing.expectEqual(a, bend(a, handle, b, 0));
    try std.testing.expectEqual(b, bend(a, handle, b, 1));
    try std.testing.expectEqual(Point{ .x = 2, .y = 2 }, bend(a, handle, b, 0.5));
    // It leaves towards the handle: 4 up for each 2 across.
    const leaves = vector.way(a, bend(a, handle, b, 0.001));
    try std.testing.expectApproxEqAbs(2, leaves.y / leaves.x, 0.01);
}
// #endregion test
