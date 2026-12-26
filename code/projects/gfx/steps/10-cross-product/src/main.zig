//! gfx: the mathematics of drawing and motion. Step 10: the cross product, and a cube with light on its sides.
//! `zig build run` prints the numbers and two pictures; `zig build run -- move` turns the cube until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const cube = @import("cube.zig");
const geometry = @import("geometry.zig");
const Triangle = @import("triangle.zig").Triangle;
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Point = geometry.Point;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region sides
    // You walk along 2, 1. Where are the others?
    const ahead: Arrow = .{ .x = 2, .y = 1 };
    try out.writeAll("way there  cross\n");
    for ([_]Arrow{ .{ .x = 1, .y = 3 }, .{ .x = 3, .y = -1 }, .{ .x = 4, .y = 2 } }) |there| {
        const c = ahead.cross(there);
        const side = if (c > 0) "left" else if (c < 0) "right" else "on the line";
        try out.print("{d:>4}, {d:>2} {d:>7}  {s}\n", .{ there.x, there.y, c, side });
    }
    // #endregion sides

    // #region triangle
    const t: Triangle = .{ .a = .{ .x = -5, .y = -4 }, .b = .{ .x = 5, .y = -2 }, .c = .{ .x = -1, .y = 5 } };
    try out.print("\narea {d}\n", .{t.area()});
    var canvas: Canvas = .{};
    cube.fill(&canvas, t, '#');
    try canvas.write(out);
    // #endregion triangle

    try out.writeAll("\n");
    try cube.draw(angle.radians(30), angle.radians(25)).write(out);
}

// #region move
/// Turns the cube once in 6 seconds, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..180) |frame| {
        try cube.draw(angle.radians(@floatFromInt(frame * 2)), angle.radians(25)).write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
    };
}
// #endregion move

test {
    _ = angle;
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = cube;
    _ = @import("direction.zig");
    _ = geometry;
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = vector;
    _ = @import("wave.zig");
}
