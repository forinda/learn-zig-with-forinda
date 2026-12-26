//! gfx: the mathematics of drawing and motion. Step 7: places and arrows, and a boat in a current.
//! `zig build run` prints the numbers and the way the boat took; `zig build run -- move` lets it cross until you press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const geometry = @import("geometry.zig");
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Point = geometry.Point;

// #region river
const start: Point = .{ .x = -4, .y = -5 };
/// Each second the boat goes 2 up by its own power, and the river takes it 1.6 to the right.
const engine: Arrow = .{ .x = 0, .y = 2 };
const river: Arrow = .{ .x = 1.6, .y = 0 };
const motion = engine.plus(river);
// #endregion river

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region way
    const here: Point = .{ .x = -4, .y = -2 };
    const there: Point = .{ .x = 2, .y = 1 };
    const way = vector.way(here, there);
    try out.print("the way there: {d}, {d}\n", .{ way.x, way.y });
    for ([_]f32{ 0, 0.25, 0.5, 1, 1.5 }) |part| {
        const p = vector.moved(here, way.times(part));
        try out.print("{d:>4} of it: at {d}, {d}\n", .{ part, p.x, p.y });
    }
    // #endregion way

    // #region crossing
    var canvas: Canvas = .{};
    for (0..11) |half| {
        const seconds = @as(f32, @floatFromInt(half)) / 2;
        canvas.plot(vector.moved(start, engine.times(seconds)), '.'); // without the river
        canvas.plot(vector.moved(start, motion.times(seconds)), '*');
    }
    try out.writeAll("\n");
    try canvas.write(out);
    // #endregion crossing
}

// #region move
/// Lets the boat cross again and again, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const frame_seconds = 1.0 / 30.0;
    var boat = start;
    while (true) {
        var canvas: Canvas = .{};
        canvas.plot(boat, 'B');
        try canvas.write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});

        boat = vector.moved(boat, motion.times(frame_seconds));
        if (boat.y > 5.5) boat = start; // off the picture
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("direction.zig");
    _ = geometry;
    _ = @import("turn.zig");
    _ = vector;
    _ = @import("wave.zig");
}
