//! Points on a circle, from an angle.

const std = @import("std");
const angle = @import("angle.zig");
const geometry = @import("geometry.zig");
const Point = geometry.Point;

// #region point
/// The point `radius` away from `centre`, `a` radians round from "straight right", counterclockwise.
pub fn pointAt(centre: Point, radius: f32, a: f32) Point {
    return .{ .x = centre.x + radius * @cos(a), .y = centre.y + radius * @sin(a) };
}
// #endregion point

// #region test
test "every point is the radius away from the centre" {
    const hub: Point = .{ .x = 2, .y = -1 };
    for (0..360) |d| {
        const p = pointAt(hub, 5, angle.radians(@floatFromInt(d)));
        try std.testing.expectApproxEqAbs(5, geometry.distance(hub, p), 0.0001);
    }
}

test "a quarter turn is straight up, and half a turn straight left" {
    const hub: Point = .{ .x = 0, .y = 0 };
    const up = pointAt(hub, 1, angle.radians(90));
    try std.testing.expectApproxEqAbs(0, up.x, 0.0001);
    try std.testing.expectApproxEqAbs(1, up.y, 0.0001);
    const left = pointAt(hub, 1, angle.radians(180));
    try std.testing.expectApproxEqAbs(-1, left.x, 0.0001);
    try std.testing.expectApproxEqAbs(0, left.y, 0.0001);
}
// #endregion test
