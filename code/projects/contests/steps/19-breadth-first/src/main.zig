//! contests: the algorithms a contest assumes. Step 19: shortest paths when every edge costs the same.

const std = @import("std");
const builtin = @import("builtin");
const graph = @import("graph.zig");
const Graph = graph.Graph;
const Edge = graph.Edge;
const unreachable_distance = graph.unreachable_distance;

const n = 1 << 19;
const degree = 8;
const m = n * degree;

var starts: [n + 1]u32 = undefined;
var targets: [m]u32 = undefined;
var edges: [m]Edge = undefined;
var distance: [n]u32 = undefined;
var other: [n]u32 = undefined;
var queue: [n]u32 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

/// Relax every edge, over and over, until a sweep changes nothing. Correct, and the thing BFS improves on.
///
/// How many sweeps it takes depends on the node numbering, not only on the graph. Distances are written in
/// place and nodes are scanned `0..n`, so an answer travelling the same way the scan runs can cross the whole
/// graph in one sweep, while one travelling against it moves a single node per sweep. The diameter bounds the
/// count from above; it does not predict it. The ring below is near that bound because half of its shortest
/// routes run backwards against the scan.
fn untilNothingChanges(g: Graph, source: u32, out: []u32) usize {
    @memset(out, unreachable_distance);
    out[source] = 0;
    var sweeps: usize = 0;
    while (true) {
        sweeps += 1;
        var changed = false;
        for (0..g.count()) |v| {
            if (out[v] == unreachable_distance) continue;
            for (g.neighbours(@intCast(v))) |w| {
                if (out[v] + 1 < out[w]) {
                    out[w] = out[v] + 1;
                    changed = true;
                }
            }
        }
        if (!changed) return sweeps;
    }
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    // A ring, so everything is reachable, plus random chords to give it some shape.
    for (0..n) |v| {
        edges[v * degree] = .{ .from = @intCast(v), .to = @intCast((v + 1) % n) };
        edges[v * degree + 1] = .{ .from = @intCast((v + 1) % n), .to = @intCast(v) };
        for (2..degree) |k| {
            edges[v * degree + k] = .{ .from = @intCast(v), .to = r.uintLessThan(u32, n) };
        }
    }

    try out.print("built in {s}, {d} nodes and {d} edges\n\n", .{ @tagName(builtin.mode), n, m });

    // #region speed
    var started = std.Io.Clock.now(.awake, init.io);
    const g = Graph.build(&starts, &targets, &edges);
    const build_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    graph.breadthFirst(g, 0, &distance, &queue);
    const bfs_ns = nowNs(init.io, started);

    var reached: usize = 0;
    var furthest: u32 = 0;
    for (distance) |d| {
        if (d != unreachable_distance) {
            reached += 1;
            furthest = @max(furthest, d);
        }
    }
    try out.print("building the graph   {d:>8.2} ms\n", .{@as(f64, @floatFromInt(build_ns)) / 1e6});
    try out.print("one search           {d:>8.2} ms\n", .{@as(f64, @floatFromInt(bfs_ns)) / 1e6});
    try out.print("{d} of {d} nodes reached, the furthest {d} steps away\n", .{ reached, n, furthest });
    try out.print("{d:.0} million nodes and edges a second\n\n", .{
        @as(f64, @floatFromInt(n + m)) / (@as(f64, @floatFromInt(bfs_ns)) / 1e9) / 1e6,
    });
    // #endregion speed

    // #region sweeps
    // The queue's advantage is not throughput, it is that one pass is enough. Relaxing until nothing changes
    // needs a sweep per layer, so the cost follows the graph's *diameter* - and the random graph above is a bad
    // place to see that, because 4 million chords make everything 9 steps from everything. A ring is the honest
    // case: 20000 nodes, no shortcuts, and the far side is 10000 steps away.
    const ring = 20_000;
    for (0..ring) |v| {
        edges[v * 2] = .{ .from = @intCast(v), .to = @intCast((v + 1) % ring) };
        edges[v * 2 + 1] = .{ .from = @intCast((v + 1) % ring), .to = @intCast(v) };
    }
    const r2 = Graph.build(starts[0 .. ring + 1], targets[0 .. ring * 2], edges[0 .. ring * 2]);

    started = std.Io.Clock.now(.awake, init.io);
    graph.breadthFirst(r2, 0, distance[0..ring], queue[0..ring]);
    const ring_bfs_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    const sweeps = untilNothingChanges(r2, 0, other[0..ring]);
    const sweep_ns = nowNs(init.io, started);

    try out.print("a ring of {d}, where the far side is {d} steps away\n", .{ ring, ring / 2 });
    try out.print("  one search              {d:>9.3} ms\n", .{@as(f64, @floatFromInt(ring_bfs_ns)) / 1e6});
    try out.print("  relax until stable      {d:>9.3} ms, {d} sweeps\n", .{
        @as(f64, @floatFromInt(sweep_ns)) / 1e6, sweeps,
    });
    try out.print("  same answer: {s}, and the queue is {d:.0}x faster\n\n", .{
        if (std.mem.eql(u32, distance[0..ring], other[0..ring])) "yes" else "NO",
        @as(f64, @floatFromInt(sweep_ns)) / @as(f64, @floatFromInt(ring_bfs_ns)),
    });
    // #endregion sweeps

    // #region weighted
    // What BFS cannot do. Two routes from 0 to 3: one hop of weight 10, or three hops of weight 1 each.
    var small_starts: [5]u32 = undefined;
    var small_targets: [4]u32 = undefined;
    const detour = Graph.build(&small_starts, &small_targets, &[_]Edge{
        .{ .from = 0, .to = 3 }, // the direct edge, if it were weighted 10
        .{ .from = 0, .to = 1 }, // 1 + 1 + 1 = 3 the long way
        .{ .from = 1, .to = 2 },
        .{ .from = 2, .to = 3 },
    });
    var small_distance: [4]u32 = undefined;
    var small_queue: [4]u32 = undefined;
    graph.breadthFirst(detour, 0, &small_distance, &small_queue);
    try out.print("a graph where one edge is worth 10 and the rest 1:\n", .{});
    try out.print("  the search says node 3 is {d} step away, cost 10\n", .{small_distance[3]});
    try out.print("  going the long way is 3 edges, cost 3\n", .{});
    try out.writeAll("Counting steps is the right answer only when every step costs the same. Step 20 is the first\n");
    try out.writeAll("way out, and it needs one more idea than a queue.\n");
    // #endregion weighted
}

test "the program's own graph gives the same answer both ways" {
    var rng = std.Random.DefaultPrng.init(7);
    const r = rng.random();
    const small = 2000;
    for (0..small) |v| {
        edges[v * 2] = .{ .from = @intCast(v), .to = @intCast((v + 1) % small) };
        edges[v * 2 + 1] = .{ .from = @intCast(v), .to = r.uintLessThan(u32, small) };
    }
    const g = Graph.build(starts[0 .. small + 1], targets[0 .. small * 2], edges[0 .. small * 2]);
    graph.breadthFirst(g, 0, distance[0..small], queue[0..small]);
    _ = untilNothingChanges(g, 0, other[0..small]);
    try std.testing.expectEqualSlices(u32, other[0..small], distance[0..small]);
}
