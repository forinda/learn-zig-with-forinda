//! One colour over another: glass, fog, and coloured light.

const std = @import("std");
const Color = @import("color.zig").Color;
const ease = @import("ease.zig");
const light = @import("light.zig");

// #region over
/// What you see when `top` lies over `under`. `cover` is how much it hides: 0 is clear air, and 1 is a wall.
pub fn over(top: Color, cover: f32, under: Color) Color {
    return light.mix(under, top, cover);
}
// #endregion over

// #region fog
/// How much the fog hides at a distance. After `half` it hides half, after twice as far three quarters, and so on.
pub fn fog(distance: f32, half: f32) f32 {
    return ease.approach(distance, half);
}
// #endregion fog

// #region tint
/// `color` in the light of a coloured lamp, or through coloured glass: each light gets through as much as `glass` lets it.
pub fn tint(color: Color, glass: Color) Color {
    return .{ .r = through(color.r, glass.r), .g = through(color.g, glass.g), .b = through(color.b, glass.b) };
}

fn through(some: u8, part: u8) u8 {
    return light.numberFor(light.amount(some) * light.amount(part));
}
// #endregion tint

// #region test
const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const blue: Color = .{ .r = 0, .g = 0, .b = 255 };
const white: Color = .{ .r = 255, .g = 255, .b = 255 };

test "clear air shows what's under it, and a wall doesn't" {
    try std.testing.expectEqual(blue, over(red, 0, blue));
    try std.testing.expectEqual(red, over(red, 1, blue));
}

test "a quarter of red hides a quarter of the blue" {
    const seen = over(red, 0.25, blue);
    try std.testing.expectApproxEqAbs(0.25, light.amount(seen.r), 0.005);
    try std.testing.expectApproxEqAbs(0.75, light.amount(seen.b), 0.005);
}

test "the last pane counts most" {
    const red_on_top = over(red, 0.5, over(blue, 0.5, white));
    const blue_on_top = over(blue, 0.5, over(red, 0.5, white));
    try std.testing.expect(red_on_top.r > red_on_top.b);
    try std.testing.expect(blue_on_top.b > blue_on_top.r);
}

test "fog: none here, half there, and never quite all" {
    try std.testing.expectEqual(0, fog(0, 2));
    try std.testing.expectApproxEqAbs(0.5, fog(2, 2), 0.0001);
    try std.testing.expectApproxEqAbs(0.75, fog(4, 2), 0.0001);
    try std.testing.expect(fog(20, 2) < 1);
}

test "red glass lets only red through" {
    try std.testing.expectEqual(red, tint(white, red));
    try std.testing.expectEqual(Color{ .r = 0, .g = 0, .b = 0 }, tint(blue, red));
}
// #endregion test
