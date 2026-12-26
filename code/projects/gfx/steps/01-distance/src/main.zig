//! gfx: the mathematics of drawing and motion. Step 1: how far apart two points are.

const std = @import("std");
const geometry = @import("geometry.zig");
const Point = geometry.Point;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region table
    const bike: Point = .{ .x = 0, .y = 0 };
    const riders = [_]Point{ .{ .x = 3, .y = 4 }, .{ .x = 5, .y = 1 }, .{ .x = -2, .y = -2 }, .{ .x = 0, .y = -6 } };
    try out.writeAll("along    up   away   in reach\n");
    for (riders) |r| {
        const near = if (geometry.within(bike, r, 5)) "yes" else "no";
        try out.print("{d:>5}  {d:>4}  {d:>5.2}   {s}\n", .{ r.x, r.y, geometry.distance(bike, r), near });
    }
    // #endregion table
    try out.writeAll("\n");

    // #region disc
    // Everywhere within 5 of the bike. A character is about twice as tall as it is wide, so one step across is half.
    var y: f32 = 5;
    while (y >= -5) : (y -= 1) {
        var x: f32 = -5;
        while (x <= 5) : (x += 0.5) {
            const here: Point = .{ .x = x, .y = y };
            try out.writeByte(if (geometry.distance(bike, here) == 0) 'o' else if (geometry.within(bike, here, 5)) '#' else ' ');
        }
        try out.writeByte('\n');
    }
    // #endregion disc
}

test {
    _ = geometry;
}
