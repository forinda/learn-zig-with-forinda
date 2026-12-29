//! contests: the algorithms a contest assumes. Step 23: every pair at once.

const std = @import("std");
const builtin = @import("builtin");
const fw = @import("floyd.zig");
const g = @import("graph.zig");
const heap = @import("heap.zig");
const dij = @import("dijkstra.zig");

const n = 1000;
var matrix: [n * n]i64 = undefined;
var starts: [n + 1]u32 = undefined;
var targets: [n * n]u32 = undefined;
var weights: [n * n]u32 = undefined;
var edges: [n * n]g.Edge = undefined;
var one_row: [n]u64 = undefined;
var room: [n * n + 1]heap.Entry = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

/// Fill both shapes from the same random graph, so the two algorithms answer the same question.
fn buildBoth(r: std.Random, count: usize, percent: u8) usize {
    fw.blank(count, matrix[0 .. count * count]);
    var m: usize = 0;
    for (0..count) |a| for (0..count) |b| {
        if (a != b and r.uintLessThan(u8, 100) < percent) {
            const w = r.intRangeAtMost(u32, 1, 100);
            matrix[a * count + b] = w;
            edges[m] = .{ .from = @intCast(a), .to = @intCast(b), .weight = w };
            m += 1;
        }
    };
    return m;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    try out.print("built in {s}\n\n", .{@tagName(builtin.mode)});

    // #region dense
    const dense_m = buildBoth(r, n, 30);
    try out.print("{d} nodes, {d} edges: dense, so m is about n^2/3\n", .{ n, dense_m });

    var started = std.Io.Clock.now(.awake, init.io);
    fw.floydWarshall(n, matrix[0 .. n * n]);
    const floyd_ns = nowNs(init.io, started);

    const graph = g.Graph.build(&starts, targets[0..dense_m], weights[0..dense_m], edges[0..dense_m]);
    started = std.Io.Clock.now(.awake, init.io);
    for (0..n) |s| dij.dijkstra(graph, @intCast(s), &one_row, &room);
    const dijkstra_ns = nowNs(init.io, started);

    try out.print("  Floyd-Warshall, O(n^3)      {d:>9.1} ms\n", .{@as(f64, @floatFromInt(floyd_ns)) / 1e6});
    try out.print("  Dijkstra from each node     {d:>9.1} ms\n", .{@as(f64, @floatFromInt(dijkstra_ns)) / 1e6});
    try out.print("  {d} inner steps for {d} pairs, {d:.1} ns each\n", .{
        n * n * n, n * n, @as(f64, @floatFromInt(floyd_ns)) / @as(f64, @floatFromInt(n * n * n)),
    });
    try out.print("  Floyd-Warshall is {d:.2}x the time of n searches here\n\n", .{
        @as(f64, @floatFromInt(floyd_ns)) / @as(f64, @floatFromInt(dijkstra_ns)),
    });
    // #endregion dense

    // #region agree
    // The two must agree, so check every pair from a few sources.
    const check_m = buildBoth(r, 300, 25);
    fw.floydWarshall(300, matrix[0 .. 300 * 300]);
    const cg = g.Graph.build(starts[0..301], targets[0..check_m], weights[0..check_m], edges[0..check_m]);

    var same = true;
    for (0..300) |s| {
        dij.dijkstra(cg, @intCast(s), one_row[0..300], &room);
        for (0..300) |t| {
            const a = matrix[s * 300 + t];
            const b = one_row[t];
            const both_far = a >= fw.far and b == dij.unreached;
            if (!both_far and @as(u64, @intCast(a)) != b) same = false;
        }
    }
    try out.print("on 300 nodes, all 90000 pairs agree with Dijkstra: {s}\n\n", .{if (same) "yes" else "NO"});
    // #endregion agree

    // #region sparse
    // Where n searches win: a sparse graph, where Dijkstra's cost follows m and Floyd-Warshall's does not.
    const sparse_m = buildBoth(r, n, 1);
    try out.print("{d} nodes but only {d} edges: sparse\n", .{ n, sparse_m });

    started = std.Io.Clock.now(.awake, init.io);
    fw.floydWarshall(n, matrix[0 .. n * n]);
    const sparse_floyd_ns = nowNs(init.io, started);

    const sg = g.Graph.build(&starts, targets[0..sparse_m], weights[0..sparse_m], edges[0..sparse_m]);
    started = std.Io.Clock.now(.awake, init.io);
    for (0..n) |s| dij.dijkstra(sg, @intCast(s), &one_row, &room);
    const sparse_dij_ns = nowNs(init.io, started);

    try out.print("  Floyd-Warshall              {d:>9.1} ms   barely moved: it works on the matrix\n", .{
        @as(f64, @floatFromInt(sparse_floyd_ns)) / 1e6,
    });
    try out.print("  Dijkstra from each node     {d:>9.1} ms\n", .{@as(f64, @floatFromInt(sparse_dij_ns)) / 1e6});
    try out.print("  n searches are now {d:.0}x faster\n", .{
        @as(f64, @floatFromInt(sparse_floyd_ns)) / @as(f64, @floatFromInt(sparse_dij_ns)),
    });
    try out.writeAll("  Not quite untouched: the loop skips its inner body where a cannot reach k, so a sparser\n");
    try out.writeAll("  matrix does less work. The n^3 bound is set by the matrix's size either way, which is the\n");
    try out.writeAll("  point - but the small drop above is reachability, not noise.\n");
    // #endregion sparse
}

test "the two algorithms agree on a graph the program's own builder made" {
    var rng = std.Random.DefaultPrng.init(3);
    const r = rng.random();
    const small = 120;
    const m = buildBoth(r, small, 20);
    fw.floydWarshall(small, matrix[0 .. small * small]);
    const graph = g.Graph.build(starts[0 .. small + 1], targets[0..m], weights[0..m], edges[0..m]);

    for (0..small) |s| {
        dij.dijkstra(graph, @intCast(s), one_row[0..small], &room);
        for (0..small) |t| {
            if (matrix[s * small + t] >= fw.far) {
                try std.testing.expectEqual(dij.unreached, one_row[t]);
            } else {
                try std.testing.expectEqual(@as(u64, @intCast(matrix[s * small + t])), one_row[t]);
            }
        }
    }
}
