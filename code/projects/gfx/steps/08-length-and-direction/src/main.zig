//! gfx: the mathematics of drawing and motion. Step 8: how long an arrow is, and which way it points.
//! `zig build run` prints two ways to move by keys; `zig build run -- move` sends a guard round three posts until you press Ctrl+C.

const std = @import("std");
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

    // #region keys
    // Every pair of keys: left, none or right, with down, none or up. The player should move 4 each second.
    const speed = 4;
    const middle: Point = .{ .x = 0, .y = 0 };
    var canvas: Canvas = .{};
    for ([_]f32{ -1, 0, 1 }) |x| {
        for ([_]f32{ -1, 0, 1 }) |y| {
            const keys: Arrow = .{ .x = x, .y = y };
            canvas.plot(vector.moved(middle, keys.times(speed)), 'x');
            const direction = keys.unit() orelse continue; // no key: stay
            canvas.plot(vector.moved(middle, direction.times(speed)), 'o');
        }
    }
    try canvas.write(out);
    // #endregion keys

    const diagonal: Arrow = .{ .x = 1, .y = 1 };
    try out.print("\nright and up: {d:.3} long, so {d:.2} a second\n", .{ diagonal.length(), diagonal.times(speed).length() });
    const fixed = diagonal.unit().?;
    try out.print("made 1 long: {d:.3}, {d:.3}, so {d:.2} a second\n", .{ fixed.x, fixed.y, fixed.times(speed).length() });

    // #region overshoot
    // Two walkers go to a coin at 1, 0, in steps of 0.3. The first never looks how far it still is.
    const coin: Point = .{ .x = 1, .y = 0 };
    var blind = middle;
    var careful = middle;
    try out.writeAll("\nblind careful\n");
    for (0..7) |_| {
        if (vector.way(blind, coin).unit()) |d| blind = vector.moved(blind, d.times(0.3));
        careful = vector.stepTowards(careful, coin, 0.3);
        try out.print("{d:>5.1} {d:>7.1}\n", .{ blind.x, careful.x });
    }
    // #endregion overshoot
}

// #region move
const posts = [_]Point{ .{ .x = -5, .y = -4 }, .{ .x = 5, .y = -4 }, .{ .x = 0, .y = 4 } };

/// Sends the guard round and round, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const speed = 5;
    const frame_seconds = 1.0 / 30.0;
    var guard = posts[0];
    var next: usize = 1;
    while (true) {
        var canvas: Canvas = .{};
        for (posts) |post| canvas.plot(post, '+');
        canvas.plot(guard, 'G');
        try canvas.write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});

        guard = vector.stepTowards(guard, posts[next], speed * frame_seconds);
        if (std.meta.eql(guard, posts[next])) next = (next + 1) % posts.len;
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
