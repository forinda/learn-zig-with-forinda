//! neuro: a neural network from nothing. Step 1: one neuron, its weights chosen by hand.

const std = @import("std");
const neuron = @import("neuron.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region table
    // Should a rider attack? The inputs: are the legs fresh, and is the finish near (1 yes, 0 no)?
    const careful: neuron.Neuron = .{ .weights = .{ 1, 1 }, .bias = -1.5 }; // both must be true
    const bold: neuron.Neuron = .{ .weights = .{ 1, 1 }, .bias = -0.5 }; // either is enough
    try out.writeAll("fresh near   careful      bold\n");
    for (neuron.cases) |case| {
        try out.print("{d:>5} {d:>4}   {d:>4.1} {s:<5} {d:>5.1} {s}\n", .{
            case[0],           case[1],
            careful.sum(case), if (careful.fires(case)) "yes" else "no",
            bold.sum(case),    if (bold.fires(case)) "yes" else "no",
        });
    }
    // #endregion table

    try out.print("\nbest neuron for both:        {d} of 4 right\n", .{neuron.bestScore(.{ false, false, false, true })});
    try out.print("best neuron for exactly one: {d} of 4 right\n", .{neuron.bestScore(.{ false, true, true, false })});
}

test {
    _ = neuron;
}
