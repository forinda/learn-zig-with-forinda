//! neuro: a neural network from nothing. Step 6: a network that finds its own weights.

const std = @import("std");
const net = @import("net.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region train
    var prng: std.Random.DefaultPrng = .init(1);
    const n: net.Net = try .init(init.arena.allocator(), prng.random(), 2, 8, 2);
    for (0..1001) |i| {
        const loss = net.learnCases(n, 0.1);
        if (i % 200 == 0) try out.print("step {d:>4}: loss {d:.4}\n", .{ i, loss });
    }
    try out.writeAll("\na b   chance of exactly one\n");
    for (&net.cases) |*case| try out.print("{d} {d}   {d:.3}\n", .{ case[0], case[1], n.forward(case)[1] });
    // #endregion train
}

test {
    _ = net;
    _ = @import("probability.zig");
    _ = @import("layer.zig");
    _ = @import("matrix.zig");
}
