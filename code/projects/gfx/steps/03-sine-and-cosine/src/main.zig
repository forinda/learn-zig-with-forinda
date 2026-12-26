//! gfx: the mathematics of drawing and motion. Step 3: sine and cosine, and a wheel drawn with them.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const circle = @import("circle.zig");
const geometry = @import("geometry.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region table
    try out.writeAll("degrees  cosine    sine\n");
    for ([_]f32{ 0, 30, 45, 60, 90, 180, 270 }) |d| {
        const a = angle.radians(d);
        try out.print("{d:>7}  {d:>6.3}  {d:>6.3}\n", .{ d, tidy(@cos(a)), tidy(@sin(a)) });
    }
    // #endregion table
    try out.writeAll("\n");

    // #region wheel
    const hub: geometry.Point = .{ .x = 0, .y = 0 };
    var canvas: Canvas = .{};
    for (0..120) |i| canvas.plot(circle.pointAt(hub, 5.2, angle.radians(@floatFromInt(i * 3))), '#');
    for (0..8) |spoke| {
        const a = angle.radians(@floatFromInt(spoke * 45));
        for (1..9) |half| canvas.plot(circle.pointAt(hub, @as(f32, @floatFromInt(half)) / 2, a), '.');
    }
    canvas.plot(hub, 'o');
    try canvas.write(out);
    // #endregion wheel
}

/// Rounding leaves numbers like -0.00000009 where the answer is 0: they'd print as -0.000.
fn tidy(x: f32) f32 {
    return if (@abs(x) < 0.0005) 0 else x;
}

test {
    _ = angle;
    _ = @import("canvas.zig");
    _ = circle;
    _ = geometry;
}
