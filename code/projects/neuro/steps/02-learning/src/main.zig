//! neuro: a neural network from nothing. Step 2: a line that finds its own weight and bias.

const std = @import("std");
const learn = @import("learn.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const rate = if (args.len > 1) try std.fmt.parseFloat(f32, args[1]) else 0.05;

    // #region train
    var line: learn.Line = .{};
    const formula = learn.slopes(line, &learn.rides);
    const measured = learn.measuredSlopes(line, &learn.rides);
    try out.print("slopes at the start: w {d:.3}, b {d:.3}\n", .{ formula.w, formula.b });
    try out.print("measured:            w {d:.3}, b {d:.3}\n\n", .{ measured.w, measured.b });
    for (0..201) |i| {
        if (i < 4 or i % 50 == 0) {
            try out.print("step {d:>3}: loss {d:.4}, w {d:.3}, b {d:.3}\n", .{ i, learn.loss(line, &learn.rides), line.w, line.b });
        }
        learn.step(&line, &learn.rides, rate);
    }
    // #endregion train
}

test {
    _ = learn;
}
