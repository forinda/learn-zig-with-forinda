//! contests: practice for stage 4. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");
const g = @import("graph.zig");
const heap = @import("heap.zig");
const bf = @import("bellman.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const base = [_]g.Edge{
        .{ .from = 0, .to = 1, .weight = 4 },
        .{ .from = 1, .to = 2, .weight = 9 },
        .{ .from = 0, .to = 2, .weight = 20 },
        .{ .from = 2, .to = 3, .weight = 2 },
    };
    var starts: [5]u32 = undefined;
    var targets: [4]u32 = undefined;
    var weights: [4]u32 = undefined;
    const graph = g.Graph.build(&starts, &targets, &weights, &base);

    var steps: [4]u32 = undefined;
    var queue: [4]u32 = undefined;
    var cost: [8]u64 = undefined;
    var room: [32]heap.Entry = undefined;

    try out.print("fewest moves 0 to 3        {?d}\n", .{problems.fewestMoves(graph, 0, 3, &steps, &queue)});
    try out.print("cheapest route 0 to 3      {?d}\n", .{problems.cheapestRoute(graph, 0, 3, cost[0..4], &room)});
    try out.print("widest route 0 to 3        {d}\n", .{problems.widestRoute(graph, 0, 3, cost[0..4], &room)});

    var doubled: [12]g.Edge = undefined;
    const made = problems.buildDoubled(4, &base, &doubled);
    var d_starts: [9]u32 = undefined;
    var d_targets: [12]u32 = undefined;
    var d_weights: [12]u32 = undefined;
    const dg = g.Graph.build(&d_starts, d_targets[0..made.len], d_weights[0..made.len], made);
    try out.print("with one edge free         {?d}\n", .{problems.cheapestWithOneFree(dg, 4, 0, 3, &cost, &room)});

    const loop = [_]bf.Edge{
        .{ .from = 0, .to = 1, .weight = 2 },
        .{ .from = 1, .to = 2, .weight = -7 },
        .{ .from = 2, .to = 1, .weight = 3 },
    };
    var signed: [3]i64 = undefined;
    try out.print("a loop that pays           {s}\n", .{if (problems.profitableLoop(3, &loop, &signed)) "yes" else "no"});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

// The test build's root is this file, and the test runner replaces `main`, so the imports above are not
// analyzed on their own: without this block the reference solutions' tests are compiled out and `zig build test`
// passes by running nothing.
test {
    _ = @import("bellman.zig");
    _ = @import("dijkstra.zig");
    _ = @import("heap.zig");
    _ = @import("problems.zig");
}
