//! gfx: the mathematics of drawing and motion. Step 21: a smooth road through any points.
//! `zig build run` draws the road, and a car's places each half second in two ways; `zig build run -- move` drives round
//! until you press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const direction = @import("direction.zig");
const Point = @import("geometry.zig").Point;
const road = @import("road.zig");

// #region points
const points = [_]Point{
    .{ .x = -4.5, .y = -3 }, .{ .x = -4, .y = 2.5 },  .{ .x = -1, .y = 3 },
    .{ .x = 0.5, .y = -1 },  .{ .x = 3.5, .y = 3.5 }, .{ .x = 4.5, .y = -3.5 },
};
// #endregion points

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    const ruler: road.Ruler = .of(&points);
    try out.print("the road is {d:.1} long\n\n", .{ruler.length()});

    var pictures: [3]Canvas = @splat(.{});
    pictures[0] = drawn(ruler);
    for (points, 0..) |p, i| pictures[0].plot(p, '1' + @as(u8, @intCast(i)));
    for (0..24) |i| {
        const part = @as(f32, @floatFromInt(i)) / 24;
        pictures[1].plot(road.at(&points, part * points.len), 'o');
        pictures[2].plot(ruler.after(part * ruler.length()), 'o');
    }
    try out.print("{s:<25}{s:<25}{s}\n", .{ "the road", "24 equal times", "24 equal ways" });
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
    // #endregion print
}

fn drawn(ruler: road.Ruler) Canvas {
    var canvas: Canvas = .{};
    for (0..200) |i| canvas.plot(ruler.after(ruler.length() * @as(f32, @floatFromInt(i)) / 200), '.');
    return canvas;
}

// #region move
/// A car that drives round and round, always looking where it's going, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const ruler: road.Ruler = .of(&points);
    const empty = drawn(ruler);
    const frames = 150;
    while (true) for (0..frames) |frame| {
        const driven = ruler.length() * @as(f32, @floatFromInt(frame)) / frames;
        const car = ruler.after(driven);
        const ahead = ruler.after(driven + 0.2);
        var canvas = empty;
        canvas.plot(car, direction.arrow(direction.towards(car, ahead)));
        try canvas.write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
    };
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("cube.zig");
    _ = direction;
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = road;
    _ = @import("spring.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
