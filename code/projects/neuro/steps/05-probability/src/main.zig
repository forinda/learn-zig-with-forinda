//! neuro: a neural network from nothing. Step 5: scores turned into probabilities, and how wrong they were.

const std = @import("std");
const probability = @import("probability.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region table
    const answers = [_][]const u8{ "verb", "noun", "determiner" };
    const scores = [_]f32{ 2, 1, -1 };
    var p = scores;
    probability.softmax(&p);
    try out.writeAll("answer       score  probability  loss if right\n");
    for (answers, scores, p, 0..) |answer, score, prob, i| {
        try out.print("{s:<11} {d:>6.1} {d:>12.3} {d:>14.3}\n", .{ answer, score, prob, probability.loss(&p, i) });
    }
    // #endregion table
}

test {
    _ = probability;
    _ = @import("layer.zig");
    _ = @import("matrix.zig");
}
