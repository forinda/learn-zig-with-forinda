//! Angles in degrees and in radians, and the distance a turning wheel rolls.

const std = @import("std");

// #region convert
/// Half a turn is 180 degrees, and pi radians.
pub fn radians(degrees_: f32) f32 {
    return degrees_ * std.math.pi / 180;
}

pub fn degrees(radians_: f32) f32 {
    return radians_ * 180 / std.math.pi;
}
// #endregion convert

// #region rolled
/// The length of an arc: how far a wheel of this radius rolls when it turns by `angle` radians.
pub fn rolled(angle: f32, radius: f32) f32 {
    return angle * radius;
}
// #endregion rolled

// #region test
test "half a turn is pi, and converting back gives the same angle" {
    try std.testing.expectApproxEqAbs(std.math.pi, radians(180), 0.0001);
    for ([_]f32{ -90, 0, 1, 57.3, 360, 725 }) |d| try std.testing.expectApproxEqAbs(d, degrees(radians(d)), 0.001);
}

test "one whole turn rolls the wheel's way round, 2 pi r" {
    try std.testing.expectApproxEqAbs(2 * std.math.pi * 0.34, rolled(radians(360), 0.34), 0.0001);
    try std.testing.expectApproxEqAbs(0.34, rolled(1, 0.34), 0.0001); // one radian: one radius
}
// #endregion test
