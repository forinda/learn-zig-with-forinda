//! From two places to an angle: which way is it, and which way to turn.

const std = @import("std");
const angle = @import("angle.zig");
const circle = @import("circle.zig");
const geometry = @import("geometry.zig");
const Point = geometry.Point;

// #region towards
/// The angle of the way from `from` to `to`: 0 is straight right, and it grows counterclockwise. From -pi to pi.
pub fn towards(from: Point, to: Point) f32 {
    return std.math.atan2(to.y - from.y, to.x - from.x);
}
// #endregion towards

// #region turn
/// The shortest turn that brings `from` to `to`: counterclockwise is positive, and it's never more than half a turn.
pub fn turn(from: f32, to: f32) f32 {
    const whole = 2 * std.math.pi;
    return @mod(to - from + std.math.pi, whole) - std.math.pi;
}
// #endregion turn

// #region arrow
/// A character that points about this way. There are eight, one for each eighth of a turn.
pub fn arrow(a: f32) u8 {
    const eighth = @round(angle.degrees(a) / 45);
    return ">/^\\</v\\"[@intFromFloat(@mod(eighth, 8))];
}
// #endregion arrow

// #region test
test "a hundred angles, to a point and back" {
    const hub: Point = .{ .x = 2, .y = -1 };
    for (0..100) |i| {
        const a = angle.radians(@as(f32, @floatFromInt(i)) * 3.6 - 179);
        try std.testing.expectApproxEqAbs(a, towards(hub, circle.pointAt(hub, 5, a)), 0.0001);
    }
}

test "the short way round, across the place where the angles jump" {
    const from = angle.radians(170);
    const to = angle.radians(-170);
    try std.testing.expectApproxEqAbs(20, angle.degrees(turn(from, to)), 0.001);
    try std.testing.expectApproxEqAbs(-20, angle.degrees(turn(to, from)), 0.001);
    try std.testing.expectApproxEqAbs(-90, angle.degrees(turn(angle.radians(90), 0)), 0.001);
}

test "an arrow for each eighth" {
    for (">/^\\</v\\", 0..) |mark, i| {
        try std.testing.expectEqual(mark, arrow(angle.radians(@floatFromInt(i * 45))));
    }
    try std.testing.expectEqual('v', arrow(angle.radians(-90)));
}
// #endregion test
