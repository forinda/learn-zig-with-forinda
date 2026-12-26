//! Arrows: how far and which way, from anywhere.

const std = @import("std");
const Point = @import("geometry.zig").Point;

// #region arrow
/// A vector: so far across and so far up. It says how to go, not where you are.
pub const Arrow = struct {
    x: f32,
    y: f32,

    /// First one, then the other.
    pub fn plus(a: Arrow, b: Arrow) Arrow {
        return .{ .x = a.x + b.x, .y = a.y + b.y };
    }

    /// `k` times as long. A negative `k` turns it round.
    pub fn times(a: Arrow, k: f32) Arrow {
        return .{ .x = a.x * k, .y = a.y * k };
    }

    // #region length
    /// How long it is: Pythagoras again.
    pub fn length(a: Arrow) f32 {
        return @sqrt(a.x * a.x + a.y * a.y);
    }

    /// The same direction, exactly 1 long. An arrow of length 0 has no direction: null.
    pub fn unit(a: Arrow) ?Arrow {
        const len = a.length();
        if (len == 0) return null;
        return a.times(1 / len);
    }
    // #endregion length
};
// #endregion arrow

// #region way
/// The arrow that takes you from one place to another: `to - from`.
pub fn way(from: Point, to: Point) Arrow {
    return .{ .x = to.x - from.x, .y = to.y - from.y };
}

/// Where you are after you follow an arrow.
pub fn moved(p: Point, by: Arrow) Point {
    return .{ .x = p.x + by.x, .y = p.y + by.y };
}
// #endregion way

// #region step
/// One step from `p` towards `target`, and never past it.
pub fn stepTowards(p: Point, target: Point, step: f32) Point {
    const there = way(p, target);
    const left = there.length();
    if (left <= step) return target;
    return moved(p, there.times(step / left));
}
// #endregion step

// #region test
test "following the way there takes you there, and back again" {
    const here: Point = .{ .x = -4, .y = -2 };
    const there: Point = .{ .x = 2, .y = 1 };
    try std.testing.expectEqual(there, moved(here, way(here, there)));
    try std.testing.expectEqual(here, moved(there, way(here, there).times(-1)));
    try std.testing.expectEqual(Point{ .x = -1, .y = -0.5 }, moved(here, way(here, there).times(0.5)));
}

test "the order of two arrows doesn't matter" {
    const a: Arrow = .{ .x = 3, .y = 1 };
    const b: Arrow = .{ .x = -1, .y = 2 };
    try std.testing.expectEqual(Arrow{ .x = 2, .y = 3 }, a.plus(b));
    try std.testing.expectEqual(a.plus(b), b.plus(a));
}
// #endregion test

// #region length-test
test "a unit arrow is 1 long and points the same way" {
    const a: Arrow = .{ .x = 3, .y = -4 };
    try std.testing.expectEqual(5, a.length());
    const u = a.unit().?;
    try std.testing.expectApproxEqAbs(1, u.length(), 0.0001);
    try std.testing.expectApproxEqAbs(0.6, u.x, 0.0001);
    try std.testing.expectApproxEqAbs(-0.8, u.y, 0.0001);
}

test "no movement has no direction" {
    const still: Arrow = .{ .x = 0, .y = 0 };
    try std.testing.expectEqual(null, still.unit());
}

test "steps are equally long, and the last one stops at the target" {
    const target: Point = .{ .x = 3, .y = 4 };
    var p: Point = .{ .x = 0, .y = 0 };
    p = stepTowards(p, target, 2);
    try std.testing.expectApproxEqAbs(3, way(p, target).length(), 0.0001);
    p = stepTowards(p, target, 2);
    p = stepTowards(p, target, 2);
    try std.testing.expectEqual(target, p);
    try std.testing.expectEqual(target, stepTowards(p, target, 2));
}
// #endregion length-test
