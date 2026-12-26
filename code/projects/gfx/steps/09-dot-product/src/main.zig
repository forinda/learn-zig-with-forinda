//! gfx: the mathematics of drawing and motion. Step 9: the dot product, and light on a ball.
//! `zig build run` prints the numbers and a ball; `zig build run -- move` takes the light round it until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const ball = @import("ball.zig");
const Canvas = @import("canvas.zig").Canvas;
const geometry = @import("geometry.zig");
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

    // #region guard
    // A guard in the middle looks to the right, and sees 60 degrees to each side.
    const guard: Point = .{ .x = 0, .y = 0 };
    const facing: Arrow = .{ .x = 1, .y = 0 };
    try out.writeAll("target    dot  angle  seen\n");
    for ([_]Point{ .{ .x = 4, .y = 0 }, .{ .x = 3, .y = 3 }, .{ .x = 0, .y = 4 }, .{ .x = -3, .y = 4 } }) |p| {
        const d = vector.way(guard, p).unit().?.dot(facing);
        const seen = if (vector.sees(guard, facing, angle.radians(60), p)) "yes" else "no";
        try out.print("{d:>2}, {d} {d:>8.2} {d:>6.0}  {s}\n", .{ p.x, p.y, d, angle.degrees(std.math.acos(d)), seen });
    }
    // #endregion guard

    // #region wall
    const speed: Arrow = .{ .x = 1, .y = -2 };
    const wall: Arrow = .{ .x = 0.6, .y = 0.8 };
    const left = vector.slide(speed, wall);
    try out.print("\ninto the wall: {d:.1}, along it: {d:.1}, {d:.1}\n\n", .{ -speed.dot(wall), left.x, left.y });
    // #endregion wall

    // #region light
    // From the top left, and a little towards you. Each number is 1 / √3, so the arrow is 1 long.
    try ball.lit(.{ -0.577, 0.577, 0.577 }).write(out);
    // #endregion light
}

// #region move
/// Takes the light round the ball in 4 seconds, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..120) |frame| {
        const a = angle.radians(@floatFromInt(frame * 3));
        try ball.lit(.{ @sin(a), 0, @cos(a) }).write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
    };
}
// #endregion move

test {
    _ = angle;
    _ = ball;
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("direction.zig");
    _ = geometry;
    _ = @import("turn.zig");
    _ = vector;
    _ = @import("wave.zig");
}
