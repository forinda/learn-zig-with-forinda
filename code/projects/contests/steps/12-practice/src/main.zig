//! contests: practice for stage 2. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");

var parent: [16]u32 = undefined;
var size: [16]u32 = undefined;

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const pairs = [_]problems.Pair{
        .{ .a = 0, .b = 1 },
        .{ .a = 1, .b = 2 },
        .{ .a = 0, .b = 2 }, // redundant: 0 and 2 are already together
        .{ .a = 3, .b = 4 },
    };
    try out.writeAll("6 items, pairs 0-1, 1-2, 0-2, 3-4\n\n");
    try out.print("groups left           {d}\n", .{problems.countGroups(6, &pairs, &parent, &size)});
    try out.print("largest group         {d}\n", .{problems.largestGroup(6, &pairs, &parent, &size)});
    try out.print("redundant pairs       {d}\n", .{problems.redundantPairs(6, &pairs, &parent, &size)});
    try out.print("pairs still needed    {d}\n", .{problems.pairsStillNeeded(6, &pairs, &parent, &size)});
    try out.print("all one group after   {?d}\n", .{problems.momentConnected(6, &pairs, &parent, &size)});

    var edges = [_]problems.Edge{
        .{ .a = 0, .b = 1, .weight = 1 },
        .{ .a = 1, .b = 2, .weight = 2 },
        .{ .a = 0, .b = 2, .weight = 5 },
    };
    try out.print("\nmaximum spanning tree of the 3-item graph: {?d}\n", .{
        problems.maxSpanningTree(3, &edges, &parent, &size),
    });

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

// The test build's root is this file, and the test runner replaces `main`, so the imports above are not
// analyzed on their own: without this block the reference solutions' tests are compiled out and `zig build test`
// passes by running nothing.
test {
    _ = @import("problems.zig");
    _ = @import("sets.zig");
}
