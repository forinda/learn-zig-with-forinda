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
