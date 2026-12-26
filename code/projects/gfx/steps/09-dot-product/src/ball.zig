//! A ball in the light, made of characters.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;

// #region dot3
/// An arrow in space: right, up, and towards you.
pub const Arrow3 = @Vector(3, f32);

/// The dot product again, with one more pair: multiply pair by pair, and add it all up.
pub fn dot3(a: Arrow3, b: Arrow3) f32 {
    return @reduce(.Add, a * b);
}
// #endregion dot3

// #region ball
/// From dark to bright.
const ramp = ".:-=+*#%@";

/// The ball, lit from the direction `light`, which is 1 long.
pub fn lit(light: Arrow3) Canvas {
    var canvas: Canvas = .{};
    for (0..Canvas.height) |row| {
        for (0..Canvas.width) |column| {
            // Where on a ball of radius 1 is this character? Off its edge, there's nothing to draw.
            const x = (@as(f32, @floatFromInt(column)) - 11) / 10.5;
            const y = (5 - @as(f32, @floatFromInt(row))) / 5.25;
            const rest = 1 - x * x - y * y;
            if (rest < 0) continue;
            // On a ball of radius 1, the place itself is the arrow that points straight out.
            const out: Arrow3 = .{ x, y, @sqrt(rest) };
            const light_here = std.math.clamp(dot3(out, light), 0, 1);
            canvas.cells[row][column] = ramp[@intFromFloat(@round(light_here * (ramp.len - 1)))];
        }
    }
    return canvas;
}
// #endregion ball

// #region test
test "bright where the light comes from, dark on the other side" {
    const canvas = lit(.{ -1, 0, 0 });
    try std.testing.expectEqual('@', canvas.cells[5][1]);
    try std.testing.expectEqual('.', canvas.cells[5][11]);
    try std.testing.expectEqual('.', canvas.cells[5][21]);
    try std.testing.expectEqual(' ', canvas.cells[0][0]);
    try std.testing.expectEqual('@', lit(.{ 0, 0, 1 }).cells[5][11]);
}
// #endregion test
