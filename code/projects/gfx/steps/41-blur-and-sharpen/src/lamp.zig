//! How bright a surface is: which way it faces, and where the light comes from.

const std = @import("std");
const ball = @import("ball.zig");
const Arrow3 = ball.Arrow3;
const Color = @import("color.zig").Color;
const light = @import("light.zig");

// #region lamp
pub const Lamp = struct {
    /// The way **to** the light, 1 long.
    way: Arrow3,
    color: Color,
    /// The light that comes from everywhere, from the sky and the ground. It's in the shade too.
    around: Color,

    /// What you see of a surface. `out` is the arrow that points straight out of it, 1 long.
    pub fn on(lamp: Lamp, surface: Color, out: Arrow3) Color {
        const straight = @max(0, ball.dot3(out, lamp.way));
        return .{
            .r = part(surface.r, lamp.color.r, lamp.around.r, straight),
            .g = part(surface.g, lamp.color.g, lamp.around.g, straight),
            .b = part(surface.b, lamp.color.b, lamp.around.b, straight),
        };
    }

    fn part(surface: u8, sun: u8, around: u8, straight: f32) u8 {
        const arrives = light.amount(around) + straight * light.amount(sun);
        return light.numberFor(@min(1, light.amount(surface) * arrives));
    }
};

pub fn unit(a: Arrow3) Arrow3 {
    return a / @as(Arrow3, @splat(@sqrt(ball.dot3(a, a))));
}
// #endregion lamp

// #region test
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const above: Lamp = .{ .way = .{ 0, 1, 0 }, .color = white, .around = black };

test "straight on it's all of the light, at 60 degrees half of it, and from behind nothing" {
    try std.testing.expectEqual(255, above.on(white, .{ 0, 1, 0 }).r);
    try std.testing.expectEqual(light.numberFor(0.5), above.on(white, .{ @sqrt(0.75), 0.5, 0 }).r);
    try std.testing.expectEqual(black, above.on(white, .{ 1, 0, 0 }));
    try std.testing.expectEqual(black, above.on(white, .{ 0, -1, 0 }));
}

test "in the shade there's still the light from around" {
    const lamp: Lamp = .{ .way = .{ 0, 1, 0 }, .color = white, .around = .{ .r = 60, .g = 70, .b = 90 } };
    try std.testing.expectEqual(lamp.around, lamp.on(white, .{ 0, -1, 0 }));
}

test "a red thing in blue light is black" {
    const lamp: Lamp = .{ .way = .{ 0, 1, 0 }, .color = .{ .r = 0, .g = 0, .b = 255 }, .around = black };
    try std.testing.expectEqual(black, lamp.on(.{ .r = 255, .g = 0, .b = 0 }, .{ 0, 1, 0 }));
}
// #endregion test
