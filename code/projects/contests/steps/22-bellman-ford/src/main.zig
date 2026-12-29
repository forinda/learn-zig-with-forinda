//! contests: the algorithms a contest assumes. Step 22: negative weights, and the cycle that has no answer.

const std = @import("std");
const builtin = @import("builtin");
const bf = @import("bellman.zig");
const Edge = bf.Edge;

const n = 20_000;
const m = n * 3;

var edges: [m]Edge = undefined;
var distance: [n]i64 = undefined;
var from: [n]u32 = undefined;
var cycle: [n]u32 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

fn buildGraph(r: std.Random, count: usize, low: i64, high: i64) usize {
    var at: usize = 0;
    for (0..count) |v| {
        edges[at] = .{ .from = @intCast(v), .to = @intCast((v + 1) % count), .weight = r.intRangeAtMost(i64, low, high) };
        edges[at + 1] = .{ .from = @intCast(v), .to = r.uintLessThan(u32, @intCast(count)), .weight = r.intRangeAtMost(i64, low, high) };
        edges[at + 2] = .{ .from = r.uintLessThan(u32, @intCast(count)), .to = @intCast(v), .weight = r.intRangeAtMost(i64, low, high) };
        at += 3;
    }
    return at;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();

    try out.print("built in {s}\n\n", .{@tagName(builtin.mode)});

    // #region cost
    // Weights from 1 to 1000: no negative edge, so Dijkstra would do, and this shows what the generality costs.
    var count = buildGraph(r, n, 1, 1000);
    var started = std.Io.Clock.now(.awake, init.io);
    const ok = bf.bellmanFord(n, edges[0..count], 0, &distance);
    const positive_ns = nowNs(init.io, started);

    var furthest: i64 = 0;
    for (distance) |d| {
        if (d != bf.unreached) furthest = @max(furthest, d);
    }
    try out.print("{d} nodes, {d} edges, all weights positive\n", .{ n, count });
    try out.print("  Bellman-Ford        {d:>9.2} ms   furthest node {d}\n", .{
        @as(f64, @floatFromInt(positive_ns)) / 1e6, furthest,
    });
    try out.print("  a negative cycle:   {s}\n", .{if (ok == null) "yes" else "no"});
    try out.print("  {d} rounds, not the {d} the bound allows: a round that changes nothing ends it\n", .{ ok.?, n - 1 });
    try out.print("  so {d} relaxations rather than n*m = {d}\n\n", .{ ok.? * count, (n - 1) * count });
    // #endregion cost

    // #region negative
    // Now let some edges be negative, but keep every cycle positive by making the negatives small.
    count = buildGraph(r, n, -2, 1000);
    started = std.Io.Clock.now(.awake, init.io);
    const verdict = bf.bellmanFord(n, edges[0..count], 0, &distance);
    const negative_ns = nowNs(init.io, started);

    try out.print("the same graph with weights from -2 to 1000\n", .{});
    try out.print("  Bellman-Ford        {d:>9.2} ms\n", .{@as(f64, @floatFromInt(negative_ns)) / 1e6});
    try out.print("  a negative cycle:   {s}\n\n", .{if (verdict == null) "yes" else "no"});
    // #endregion negative

    // #region cycle
    // And a graph that really does have one, found and then shown.
    count = buildGraph(r, 2000, -40, 60);
    started = std.Io.Clock.now(.awake, init.io);
    const found = bf.findNegativeCycle(2000, edges[0..count], distance[0..2000], from[0..2000], cycle[0..2000]);
    const find_ns = nowNs(init.io, started);

    try out.print("2000 nodes, {d} edges, weights from -40 to 60\n", .{count});
    if (found) |c| {
        var total: i64 = 0;
        for (c, 0..) |v, i| {
            const next = c[(i + 1) % c.len];
            for (edges[0..count]) |e| {
                if (e.from == v and e.to == next) {
                    total += e.weight;
                    break;
                }
            }
        }
        try out.print("  a negative cycle of {d} nodes, total weight {d}, found in {d:.2} ms\n", .{
            c.len, total, @as(f64, @floatFromInt(find_ns)) / 1e6,
        });
        try out.print("  first few nodes:", .{});
        for (c[0..@min(c.len, 8)]) |v| try out.print(" {d}", .{v});
        try out.writeAll(if (c.len > 8) " ...\n" else "\n");
        try out.writeAll("  Going round it again costs less than not going. There is no shortest path to report.\n");
    } else {
        try out.writeAll("  no negative cycle\n");
    }
    // #endregion cycle
}

test "the verdict on the program's own graphs matches a long relaxation" {
    var rng = std.Random.DefaultPrng.init(99);
    const r = rng.random();
    const small = 400;
    const count = buildGraph(r, small, -5, 50);

    const verdict = bf.bellmanFord(small, edges[0..count], 0, distance[0..small]);

    var check: [400]i64 = undefined;
    @memset(&check, bf.unreached);
    check[0] = 0;
    for (0..small * 2) |_| {
        for (edges[0..count]) |e| {
            if (check[e.from] == bf.unreached) continue;
            check[e.to] = @min(check[e.to], check[e.from] + e.weight);
        }
    }
    var moving = false;
    for (edges[0..count]) |e| {
        if (check[e.from] != bf.unreached and check[e.from] + e.weight < check[e.to]) moving = true;
    }
    try std.testing.expectEqual(moving, verdict == null);
}
