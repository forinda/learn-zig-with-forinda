//! gfx: the mathematics of drawing and motion. Step 6: adding angles, and a ship that turns.
//! `zig build run` prints the ship twice; `zig build run -- move` spins it until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const geometry = @import("geometry.zig");
const turn = @import("turn.zig");
const Point = geometry.Point;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    for ([_]f32{ 0, 60 }) |d| {
        try out.print("{d} degrees\n", .{d});
        try picture(angle.radians(d)).write(out);
    }

    // #region drift
    // One degree at a time, each turn starting from the last answer. A whole turn is 360 of them.
    var p: Point = .{ .x = 4, .y = 0 };
    var count: u32 = 0;
    for ([_]u32{ 360, 36_000, 3_600_000 }) |total| {
        while (count < total) : (count += 1) p = turn.turned(p, angle.radians(1));
        try out.print("after {d:>7} small turns: {d:.4}, {d:.4}\n", .{ total, p.x, p.y });
    }
    // #endregion drift
}

// #region picture
/// A ship that points right, as four corners.
const ship = [_]Point{ .{ .x = 5, .y = 0 }, .{ .x = -3, .y = 3 }, .{ .x = -1, .y = 0 }, .{ .x = -3, .y = -3 } };

/// The ship turned by `a`: turn the corners, and then draw the edges between them.
fn picture(a: f32) Canvas {
    var canvas: Canvas = .{};
    for (ship, 0..) |corner, i| {
        const from = turn.turned(corner, a);
        const to = turn.turned(ship[(i + 1) % ship.len], a);
        for (0..40) |k| {
            const part = @as(f32, @floatFromInt(k)) / 40;
            canvas.plot(.{ .x = from.x + (to.x - from.x) * part, .y = from.y + (to.y - from.y) * part }, '#');
        }
    }
    canvas.plot(turn.turned(ship[0], a), '@');
    return canvas;
}
// #endregion picture

// #region move
/// Spins the ship once in 2 seconds, 30 pictures a second, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..60) |frame| {
        // Always from the ship as it was drawn, by the whole angle so far: nothing can add up.
        try picture(angle.radians(@floatFromInt(frame * 6))).write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
    };
}
// #endregion move

test {
    _ = angle;
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("direction.zig");
    _ = geometry;
    _ = turn;
    _ = @import("wave.zig");
}
