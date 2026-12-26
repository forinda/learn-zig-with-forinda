//! gfx: the mathematics of drawing and motion. Step 15: parts that hang on parts.
//! `zig build run` prints a bicycle at two moments; `zig build run -- move` rides it until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const matrix = @import("matrix.zig");
const part = @import("part.zig");
const place = @import("place.zig");
const Place = place.Place;
const Point = @import("geometry.zig").Point;

const nought: Point = .{ .x = 0, .y = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    for ([_]f32{ 0, 1.5 }) |ridden| {
        const parts = bicycle(ridden);
        var world: [parts.len]Place = undefined;
        part.inWorld(&parts, &world);
        const hub = place.put(world[front], nought);
        const valve = place.put(world[front], .{ .x = 0, .y = wheel_radius });
        try out.print("ridden {d:.1}: front hub at {d:.2}, {d:.2} and its valve at {d:.2}, {d:.2}\n", .{ ridden, hub.x, hub.y, valve.x, valve.y });
        try draw(&world, place.camera(.{ .x = 0, .y = 1.5 }, 1)).write(out);
    }
    // #endregion print
}

// #region bicycle
const wheel_radius = 1.7;
const frame = 0;
const back = 1;
const front = 2;

/// The bicycle after riding `ridden` to the right. The wheels don't know where the road is.
fn bicycle(ridden: f32) [3]part.Part {
    // A wheel rolls one radius forward for each radian, and clockwise.
    const spin = place.from(matrix.rotation(-ridden / wheel_radius));
    return .{
        .{ .parent = null, .on_parent = place.move(ridden, wheel_radius) },
        .{ .parent = frame, .on_parent = place.chain(&.{ spin, place.move(-2.4, 0) }) },
        .{ .parent = frame, .on_parent = place.chain(&.{ spin, place.move(2.4, 0) }) },
    };
}
// #endregion bicycle

// #region draw
fn draw(world: *const [3]Place, camera: Place) Canvas {
    var canvas: Canvas = .{};
    for ([_]usize{ back, front }) |wheel| {
        const at = camera.times(3, world[wheel]);
        for (0..36) |i| {
            const a = angle.radians(@floatFromInt(i * 10));
            canvas.plot(place.put(at, .{ .x = wheel_radius * @cos(a), .y = wheel_radius * @sin(a) }), '.');
        }
        line(&canvas, at, nought, .{ .x = 0, .y = wheel_radius }, 'o'); // one spoke, with the valve at its end
    }
    const at = camera.times(3, world[frame]);
    line(&canvas, at, .{ .x = -2.4, .y = 0 }, .{ .x = -1, .y = 2.6 }, '#');
    line(&canvas, at, .{ .x = -1, .y = 2.6 }, .{ .x = 1.6, .y = 2.6 }, '#');
    line(&canvas, at, .{ .x = 1.6, .y = 3.4 }, .{ .x = 2.4, .y = 0 }, '#');
    return canvas;
}

/// A line between two points of a part that is `at` this place.
fn line(canvas: *Canvas, at: Place, from: Point, to: Point, mark: u8) void {
    for (0..21) |i| {
        const t = @as(f32, @floatFromInt(i)) / 20;
        const p: Point = .{ .x = from.x + (to.x - from.x) * t, .y = from.y + (to.y - from.y) * t };
        canvas.plot(place.put(at, p), mark);
    }
}
// #endregion draw

// #region move
/// Rides past a row of posts, with the camera on the bicycle, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    // One turn of the wheel. The posts are just as far apart, so the picture after it is the first one again.
    const round = 2 * std.math.pi * wheel_radius;
    while (true) for (0..90) |i| {
        const ridden = round * @as(f32, @floatFromInt(i)) / 90;
        const parts = bicycle(ridden);
        var world: [parts.len]Place = undefined;
        part.inWorld(&parts, &world);
        const camera = place.camera(.{ .x = ridden, .y = 1.5 }, 1);
        var canvas = draw(&world, camera);
        for ([_]f32{ 0, round }) |x| line(&canvas, camera, .{ .x = x, .y = -1 }, .{ .x = x, .y = -2 }, '|');
        try canvas.write(out);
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
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = matrix;
    _ = part;
    _ = place;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
