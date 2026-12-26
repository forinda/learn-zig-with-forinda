//! neuro: a neural network from nothing. Step 3: arrays, and the parts of NumPy a network needs.
//!
//!     neuro          power in three stages by four riders, worked on as NumPy would
//!     neuro bench    two ways to multiply matrices, timed

const std = @import("std");
const matrix = @import("matrix.zig");
const Matrix = matrix.Matrix;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len > 1 and std.mem.eql(u8, args[1], "bench")) return bench(init.io, arena, out);

    // #region demo
    // Watts: a row for each rider, a column for each stage.
    const watts: Matrix = try .from(arena, 4, 3, &.{ 280, 310, 250, 300, 350, 265, 210, 240, 190, 260, 280, 255 });
    const stage_mean = try matrix.mean(arena, watts, .down);
    try out.print("watts\n{f}\nmean of each stage\n{f}\n", .{ watts, stage_mean });
    try out.print("mean of each rider\n{f}\n", .{try matrix.mean(arena, watts, .across)});
    try out.print("above or below the stage's mean\n{f}\n", .{try matrix.zip(arena, watts, stage_mean, matrix.sub)});

    // Points: how much each stage counts towards the climber's and the sprinter's prize.
    const counts: Matrix = try .from(arena, 3, 2, &.{ 0.2, 0.5, 0.7, 0.1, 0.1, 0.4 });
    const points = try matrix.mul(arena, watts, counts);
    try out.print("points: watts x counts\n{f}\n", .{points});
    try out.print("best climber: rider {d}\n", .{matrix.argMax((try points.transpose(arena)).row(0))});
    // #endregion demo
}

// #region bench
fn bench(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const n = 512;
    var prng: std.Random.DefaultPrng = .init(1);
    const a: Matrix = try .init(arena, n, n);
    const b: Matrix = try .init(arena, n, n);
    for (a.data, b.data) |*x, *y| {
        x.* = prng.random().float(f32);
        y.* = prng.random().float(f32);
    }
    inline for (.{ .{ "by definition", matrix.mulByDefinition }, .{ "along rows", matrix.mul } }) |way| {
        const start = std.Io.Clock.awake.now(io);
        const answer = try way[1](arena, a, b);
        const took = start.durationTo(std.Io.Clock.awake.now(io));
        try out.print("{s:<14} {d:>4} ms   (corner {d:.2})\n", .{ way[0], @as(u64, @intCast(took.toMilliseconds())), answer.at(0, 0) });
    }
}
// #endregion bench

test {
    _ = matrix;
}
