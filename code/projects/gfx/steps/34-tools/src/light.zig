//! From the numbers in a colour to real amounts of light, and back.

const std = @import("std");
const Color = @import("color.zig").Color;
const ease = @import("ease.zig");

// #region curve
/// How much light a number gives: 0 is none, and 1 is as much as 255 gives.
pub fn amount(number: u8) f32 {
    const part = @as(f32, @floatFromInt(number)) / 255;
    if (part <= 0.04045) return part / 12.92;
    return std.math.pow(f32, (part + 0.055) / 1.055, 2.4);
}

/// The number that gives this much light. More than 1 can't be shown, so it's 255.
pub fn numberFor(light: f32) u8 {
    const some = std.math.clamp(light, 0, 1);
    const part = if (some <= 0.0031308) some * 12.92 else 1.055 * std.math.pow(f32, some, 1.0 / 2.4) - 0.055;
    return @intFromFloat(@round(part * 255));
}
// #endregion curve

// #region mix
/// Part `t` of the way from `a` to `b`, measured in light and not in numbers.
pub fn mix(a: Color, b: Color, t: f32) Color {
    return .{ .r = mixOne(a.r, b.r, t), .g = mixOne(a.g, b.g, t), .b = mixOne(a.b, b.b, t) };
}

fn mixOne(a: u8, b: u8, t: f32) u8 {
    return numberFor(ease.mix(amount(a), amount(b), t));
}
// #endregion mix

// #region test
test "half the light of white is 188, and 128 is about a fifth" {
    try std.testing.expectEqual(188, numberFor(0.5));
    try std.testing.expectApproxEqAbs(0.216, amount(128), 0.001);
}

test "every number comes back as it was" {
    for (0..256) |i| try std.testing.expectEqual(i, numberFor(amount(@intCast(i))));
}

test "halfway between red and green, both give half of their light" {
    const red: Color = .{ .r = 255, .g = 0, .b = 0 };
    const green: Color = .{ .r = 0, .g = 255, .b = 0 };
    try std.testing.expectEqual(Color{ .r = 188, .g = 188, .b = 0 }, mix(red, green, 0.5));
    try std.testing.expectEqual(red, mix(red, green, 0));
    try std.testing.expectEqual(green, mix(red, green, 1));
}
// #endregion test
