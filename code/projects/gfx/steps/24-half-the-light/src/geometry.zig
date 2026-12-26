//! Points on a flat map, and how far apart they are.

const std = @import("std");

// #region distance
/// A place on the map: x to the right, y up.
pub const Point = struct { x: f32, y: f32 };

/// How far it is from `a` to `b` in a straight line. Pythagoras: its square is the squares of the two sides, added.
pub fn distance(a: Point, b: Point) f32 {
    const dx = b.x - a.x;
    const dy = b.y - a.y;
    return @sqrt(dx * dx + dy * dy);
}
// #endregion distance

// #region within
/// Is `b` at most `reach` from `a`? Compares the squares, so it needs no square root.
pub fn within(a: Point, b: Point, reach: f32) bool {
    const dx = b.x - a.x;
    const dy = b.y - a.y;
    return dx * dx + dy * dy <= reach * reach;
}
// #endregion within

// #region test
test "3 along and 4 up is 5 away, whichever way you measure" {
    const home: Point = .{ .x = 0, .y = 0 };
    for ([_]Point{ .{ .x = 3, .y = 4 }, .{ .x = -3, .y = 4 }, .{ .x = -4, .y = -3 } }) |p| {
        try std.testing.expectApproxEqAbs(5, distance(home, p), 0.0001);
        try std.testing.expectApproxEqAbs(5, distance(p, home), 0.0001);
    }
}

test "within agrees with distance, the edge included" {
    const bike: Point = .{ .x = 1, .y = 2 };
    try std.testing.expect(within(bike, .{ .x = 4, .y = 6 }, 5));
    try std.testing.expect(!within(bike, .{ .x = 4, .y = 6 }, 4.99));
    try std.testing.expect(within(bike, bike, 0));
}
// #endregion test
