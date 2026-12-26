//! gfx: the mathematics of drawing and motion. Step 4: which way something is, and which way to turn.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const direction = @import("direction.zig");
const geometry = @import("geometry.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region table
    const bike: geometry.Point = .{ .x = 0, .y = 0 };
    const riders = [_]geometry.Point{ .{ .x = 3, .y = 4 }, .{ .x = -3, .y = 4 }, .{ .x = -3, .y = -4 }, .{ .x = 3, .y = -4 } };
    try out.writeAll("along    up   slope    atan   atan2\n");
    for (riders) |r| {
        const slope = r.y / r.x;
        const a = direction.towards(bike, r);
        try out.print("{d:>5} {d:>5}  {d:>6.2}  {d:>6.1}  {d:>6.1}\n", .{ r.x, r.y, slope, angle.degrees(std.math.atan(slope)), angle.degrees(a) });
    }
    // #endregion table
    try out.writeAll("\n");

    // #region field
    const target: geometry.Point = .{ .x = 2, .y = 1 };
    var canvas: Canvas = .{};
    var y: f32 = -5;
    while (y <= 5) : (y += 1) {
        var x: f32 = -5;
        while (x <= 5) : (x += 1) {
            const here: geometry.Point = .{ .x = x, .y = y };
            canvas.plot(here, direction.arrow(direction.towards(here, target)));
        }
    }
    canvas.plot(target, 'o');
    try canvas.write(out);
    // #endregion field
    try out.writeAll("\n");

    // #region turn
    const facing = angle.radians(170);
    const wanted = angle.radians(-170);
    try out.print("170 to -170: subtract {d:.0}, turn {d:.0}\n", .{
        angle.degrees(wanted - facing), angle.degrees(direction.turn(facing, wanted)),
    });
    // #endregion turn
}

test {
    _ = angle;
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = direction;
    _ = geometry;
}
