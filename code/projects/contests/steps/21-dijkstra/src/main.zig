//! contests: the algorithms a contest assumes. Step 21: shortest paths for any non-negative weights.

const std = @import("std");
const builtin = @import("builtin");
const g = @import("graph.zig");
const Graph = g.Graph;
const Edge = g.Edge;
const heap = @import("heap.zig");
const dij = @import("dijkstra.zig");

const n = 1 << 19;
const degree = 8;
const m = n * degree;

var starts: [n + 1]u32 = undefined;
var targets: [m]u32 = undefined;
var weights: [m]u32 = undefined;
var edges: [m]Edge = undefined;
var distance: [n]u64 = undefined;
var other: [n]u64 = undefined;
var room: [m + 1]heap.Entry = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

/// Dijkstra without a heap: scan every node to find the nearest unsettled one. O(n^2 + m).
fn dijkstraByScanning(graph: Graph, source: u32, out: []u64, done: []bool) void {
    @memset(out, dij.unreached);
    @memset(done, false);
    out[source] = 0;
    while (true) {
        var best: u64 = dij.unreached;
        var at: ?u32 = null;
        for (0..graph.count()) |v| {
            if (!done[v] and out[v] < best) {
                best = out[v];
                at = @intCast(v);
            }
        }
        const v = at orelse return;
        done[v] = true;
        const e = graph.edgesFrom(v);
        for (e.to, e.w) |w, cost| {
            if (out[v] + cost < out[w]) out[w] = out[v] + cost;
        }
    }
}

var settled: [n]bool = undefined;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    for (0..n) |v| {
        edges[v * degree] = .{ .from = @intCast(v), .to = @intCast((v + 1) % n), .weight = r.intRangeAtMost(u32, 1, 1000) };
        edges[v * degree + 1] = .{ .from = @intCast((v + 1) % n), .to = @intCast(v), .weight = r.intRangeAtMost(u32, 1, 1000) };
        for (2..degree) |k| {
            edges[v * degree + k] = .{ .from = @intCast(v), .to = r.uintLessThan(u32, n), .weight = r.intRangeAtMost(u32, 1, 1000) };
        }
    }

    try out.print("built in {s}, {d} nodes, {d} edges, weights 1 to 1000\n\n", .{ @tagName(builtin.mode), n, m });
    const graph = Graph.build(&starts, &targets, &weights, &edges);

    // #region speed
    var started = std.Io.Clock.now(.awake, init.io);
    dij.dijkstra(graph, 0, &distance, &room);
    const heap_ns = nowNs(init.io, started);

    var furthest: u64 = 0;
    for (distance) |d| {
        if (d != dij.unreached) furthest = @max(furthest, d);
    }
    try out.print("with a binary heap   {d:>9.2} ms\n", .{@as(f64, @floatFromInt(heap_ns)) / 1e6});
    try out.print("  furthest node is {d} away\n", .{furthest});
    try out.print("  {d:.1} million edges a second, at log2({d}) = {d} per heap operation\n\n", .{
        @as(f64, @floatFromInt(m)) / (@as(f64, @floatFromInt(heap_ns)) / 1e9) / 1e6,
        n,
        std.math.log2_int(usize, n),
    });
    // #endregion speed

    // #region scanning
    // The same algorithm with the heap replaced by a scan of every node, on a graph small enough to survive it.
    const small = 20_000;
    var count: usize = 0;
    for (0..small) |v| {
        edges[count] = .{ .from = @intCast(v), .to = @intCast((v + 1) % small), .weight = r.intRangeAtMost(u32, 1, 1000) };
        edges[count + 1] = .{ .from = @intCast((v + 1) % small), .to = @intCast(v), .weight = r.intRangeAtMost(u32, 1, 1000) };
        edges[count + 2] = .{ .from = @intCast(v), .to = r.uintLessThan(u32, small), .weight = r.intRangeAtMost(u32, 1, 1000) };
        count += 3;
    }
    const sg = Graph.build(starts[0 .. small + 1], targets[0..count], weights[0..count], edges[0..count]);

    started = std.Io.Clock.now(.awake, init.io);
    dij.dijkstra(sg, 0, distance[0..small], &room);
    const fast_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    dijkstraByScanning(sg, 0, other[0..small], settled[0..small]);
    const scan_ns = nowNs(init.io, started);

    try out.print("{d} nodes, {d} edges: the same algorithm, two ways of picking the next node\n", .{ small, count });
    try out.print("  heap, O(m log n)       {d:>9.3} ms\n", .{@as(f64, @floatFromInt(fast_ns)) / 1e6});
    try out.print("  scan,  O(n^2 + m)      {d:>9.3} ms\n", .{@as(f64, @floatFromInt(scan_ns)) / 1e6});
    try out.print("  same answer: {s}, heap {d:.0}x faster\n\n", .{
        if (std.mem.eql(u64, distance[0..small], other[0..small])) "yes" else "NO",
        @as(f64, @floatFromInt(scan_ns)) / @as(f64, @floatFromInt(fast_ns)),
    });
    // #endregion scanning

    // #region dense
    // Where the scan wins: a graph dense enough that m is near n^2, so the heap's log factor is pure cost.
    const d_n = 1500;
    count = 0;
    for (0..d_n) |a| for (0..d_n) |b| {
        if (a != b and r.uintLessThan(u8, 100) < 40) {
            edges[count] = .{ .from = @intCast(a), .to = @intCast(b), .weight = r.intRangeAtMost(u32, 1, 1000) };
            count += 1;
        }
    };
    const dg = Graph.build(starts[0 .. d_n + 1], targets[0..count], weights[0..count], edges[0..count]);

    started = std.Io.Clock.now(.awake, init.io);
    dij.dijkstra(dg, 0, distance[0..d_n], &room);
    const dense_heap_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    dijkstraByScanning(dg, 0, other[0..d_n], settled[0..d_n]);
    const dense_scan_ns = nowNs(init.io, started);

    try out.print("{d} nodes but {d} edges, so m is close to n^2\n", .{ d_n, count });
    try out.print("  heap                   {d:>9.3} ms\n", .{@as(f64, @floatFromInt(dense_heap_ns)) / 1e6});
    try out.print("  scan                   {d:>9.3} ms\n", .{@as(f64, @floatFromInt(dense_scan_ns)) / 1e6});
    try out.print("  same answer: {s}, and the heap's lead is now {d:.2}x\n", .{
        if (std.mem.eql(u64, distance[0..d_n], other[0..d_n])) "yes" else "NO",
        @as(f64, @floatFromInt(dense_scan_ns)) / @as(f64, @floatFromInt(dense_heap_ns)),
    });
    // #endregion dense
}

test "the heap and the scan agree on the program's own kind of graph" {
    const small = 3000;
    var count: usize = 0;
    var rng = std.Random.DefaultPrng.init(5);
    const r = rng.random();
    for (0..small) |v| {
        edges[count] = .{ .from = @intCast(v), .to = @intCast((v + 1) % small), .weight = r.intRangeAtMost(u32, 1, 100) };
        edges[count + 1] = .{ .from = @intCast(v), .to = r.uintLessThan(u32, small), .weight = r.intRangeAtMost(u32, 1, 100) };
        count += 2;
    }
    const graph = Graph.build(starts[0 .. small + 1], targets[0..count], weights[0..count], edges[0..count]);
    dij.dijkstra(graph, 0, distance[0..small], &room);
    dijkstraByScanning(graph, 0, other[0..small], settled[0..small]);
    try std.testing.expectEqualSlices(u64, other[0..small], distance[0..small]);
}
