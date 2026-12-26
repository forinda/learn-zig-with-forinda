//! gfx: the mathematics of drawing and motion. Step 5: waves in time, and a picture that moves.
//! `zig build run` prints a table and a picture; `zig build run -- move` lets the picture move until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const wave = @import("wave.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region table
    const bob: wave.Wave = .{ .height = 2, .rate = 0.5 };
    const ahead: wave.Wave = .{ .height = 2, .rate = 0.5, .start = angle.radians(90) };
    const beat: wave.Wave = .{ .height = 1, .rate = 0.5 };
    try out.writeAll("seconds    bob  ahead  light\n");
    for ([_]f32{ 0, 0.25, 0.5, 1, 1.5, 2, 2.5 }) |t| {
        const light = wave.between(20, 100, beat.at(t));
        try out.print("{d:>7.2}  {d:>5.2}  {d:>5.2}  {d:>4.0}%\n", .{ t, tidy(bob.at(t)), tidy(ahead.at(t)), light });
    }
    // #endregion table
    try out.writeAll("\n");
    try picture(0).write(out);
}

// #region picture
/// The sea at one moment. Every column is the same wave, but the further right, the later it is. The float in the
/// middle is one of them.
fn picture(seconds: f32) Canvas {
    var canvas: Canvas = .{};
    for (0..Canvas.width) |column| {
        const x = @as(f32, @floatFromInt(column)) / 2 - 5.5;
        const water: wave.Wave = .{ .height = 3, .rate = 0.5, .start = -0.8 * x };
        canvas.plot(.{ .x = x, .y = water.at(seconds) }, if (x == 0) 'O' else '~');
    }
    return canvas;
}
// #endregion picture

// #region move
/// Draws a picture 30 times a second, each one over the last, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    // The sea is the same again after 2 seconds, so 60 pictures are the whole film.
    while (true) for (0..60) |frame| {
        try picture(@as(f32, @floatFromInt(frame)) / 30).write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        // Up to the first line of this picture, and clear from there down.
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
    };
}
// #endregion move

/// Rounding leaves numbers like -0.00000009 where the answer is 0: they'd print as -0.00.
fn tidy(x: f32) f32 {
    return if (@abs(x) < 0.005) 0 else x;
}

test "the sea moves right: half a second later, every crest is further along" {
    // A quarter of a wave later, the column at x has the height the one a quarter of a wave to its left had.
    const quarter = std.math.pi / 2.0 / 0.8;
    const here: wave.Wave = .{ .height = 3, .rate = 0.5, .start = -0.8 * 2.0 };
    const left: wave.Wave = .{ .height = 3, .rate = 0.5, .start = -0.8 * (2.0 - quarter) };
    try std.testing.expectApproxEqAbs(left.at(0), here.at(0.5), 0.0001);
}

test {
    _ = angle;
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("direction.zig");
    _ = @import("geometry.zig");
    _ = wave;
}
