//! contests: the algorithms a contest assumes. Step 11: the cheapest way to connect everything.

const std = @import("std");
const builtin = @import("builtin");
const mst = @import("mst.zig");
const Edge = mst.Edge;

const n = 200_000;
const m = 1_000_000;
var edges: [m]Edge = undefined;
var parent: [n]u32 = undefined;
var size: [n]u32 = undefined;

/// A random graph, with a path through every item first so it is certainly all one piece.
fn buildGraph(seed: u64) []Edge {
    var rng = std.Random.DefaultPrng.init(seed);
    const r = rng.random();
    for (edges[0 .. n - 1], 0..) |*e, i| e.* = .{
        .a = @intCast(i),
        .b = @intCast(i + 1),
        .weight = r.intRangeAtMost(i64, 1, 1_000_000),
    };
    for (edges[n - 1 ..]) |*e| e.* = .{
        .a = r.intRangeLessThan(u32, 0, n),
        .b = r.intRangeLessThan(u32, 0, n),
        .weight = r.intRangeAtMost(i64, 1, 1_000_000),
    };
    return edges[0..m];
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    try out.print("built in {s}\n{d} items, {d} connections\n\n", .{ @tagName(builtin.mode), n, m });

    const graph = buildGraph(2026);
    const started = std.Io.Clock.now(.awake, init.io);
    const total = mst.kruskal(graph, n, &parent, &size);
    const ns: u64 = @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, init.io)).nanoseconds, 1));

    try out.print("minimum spanning tree weight: {?d}\n", .{total});
    try out.print("took {d:.1} ms, of which the sort is nearly all\n\n", .{@as(f64, @floatFromInt(ns)) / 1e6});

    // #region small
    // The same thing on a graph small enough to check the other way round.
    const small_n = 9;
    var small = [_]Edge{
        .{ .a = 0, .b = 1, .weight = 4 }, .{ .a = 0, .b = 7, .weight = 8 },
        .{ .a = 1, .b = 2, .weight = 8 }, .{ .a = 1, .b = 7, .weight = 11 },
        .{ .a = 2, .b = 3, .weight = 7 }, .{ .a = 2, .b = 8, .weight = 2 },
        .{ .a = 2, .b = 5, .weight = 4 }, .{ .a = 3, .b = 4, .weight = 9 },
        .{ .a = 3, .b = 5, .weight = 14 }, .{ .a = 4, .b = 5, .weight = 10 },
        .{ .a = 5, .b = 6, .weight = 2 }, .{ .a = 6, .b = 7, .weight = 1 },
        .{ .a = 6, .b = 8, .weight = 6 }, .{ .a = 7, .b = 8, .weight = 7 },
    };
    var inside: [small_n]bool = undefined;
    const by_prim = mst.prim(&small, small_n, &inside);
    const by_kruskal = mst.kruskal(&small, small_n, &parent, &size);
    try out.print("nine-item graph: Kruskal {?d}, Prim {?d}, agree: {s}\n", .{
        by_kruskal,
        by_prim,
        if (by_kruskal == by_prim) "yes" else "NO",
    });
    // #endregion small

    try out.writeAll("\nFour steps of disjoint sets, and the algorithm that uses them is nine lines.\n");
}

test "the large graph is connected, so it has a tree" {
    const graph = buildGraph(11);
    try std.testing.expect(mst.kruskal(graph, n, &parent, &size) != null);
}
