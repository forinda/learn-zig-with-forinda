//! Turning points, and with them whole drawings.

const std = @import("std");
const angle = @import("angle.zig");
const circle = @import("circle.zig");
const geometry = @import("geometry.zig");
const Point = geometry.Point;

// #region turned
/// `p` turned by `a` radians round 0, 0, counterclockwise.
pub fn turned(p: Point, a: f32) Point {
    const c = @cos(a);
    const s = @sin(a);
    return .{ .x = p.x * c - p.y * s, .y = p.x * s + p.y * c };
}
// #endregion turned

// #region around
/// `p` turned by `a` radians round `pivot`: move the pivot to 0, 0, turn, and move back.
pub fn turnedAround(p: Point, pivot: Point, a: f32) Point {
    const t = turned(.{ .x = p.x - pivot.x, .y = p.y - pivot.y }, a);
    return .{ .x = t.x + pivot.x, .y = t.y + pivot.y };
}
// #endregion around

// #region test
const middle: Point = .{ .x = 0, .y = 0 };

fn expectPoint(x: f32, y: f32, p: Point) !void {
    try std.testing.expectApproxEqAbs(x, p.x, 0.0001);
    try std.testing.expectApproxEqAbs(y, p.y, 0.0001);
}

test "a quarter turn takes right to up, and up to left" {
    try expectPoint(0, 1, turned(.{ .x = 1, .y = 0 }, angle.radians(90)));
    try expectPoint(-1, 0, turned(.{ .x = 0, .y = 1 }, angle.radians(90)));
    try expectPoint(-1, 3, turned(.{ .x = 3, .y = 1 }, angle.radians(90)));
}

test "turning by b takes the point at a to the point at a + b" {
    for (0..24) |i| {
        for (0..24) |j| {
            const a = angle.radians(@floatFromInt(i * 15));
            const b = angle.radians(@floatFromInt(j * 15));
            const sum = circle.pointAt(middle, 1, a + b);
            try expectPoint(sum.x, sum.y, turned(circle.pointAt(middle, 1, a), b));
        }
    }
}

test "the pivot stays, and the distance to it too" {
    const pivot: Point = .{ .x = 2, .y = -1 };
    const p: Point = .{ .x = 5, .y = 3 };
    try expectPoint(2, -1, turnedAround(pivot, pivot, 1));
    try std.testing.expectApproxEqAbs(5, geometry.distance(pivot, turnedAround(p, pivot, 1)), 0.0001);
}
// #endregion test
