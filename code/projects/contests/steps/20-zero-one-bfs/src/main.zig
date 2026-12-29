//! contests: the algorithms a contest assumes. Step 20: shortest paths when edges cost 0 or 1.

const std = @import("std");
const builtin = @import("builtin");
const g = @import("graph.zig");
const zo = @import("zeroone.zig");
const Graph = g.Graph;
const Edge = g.Edge;

const side = 1000;
const n = side * side;
const m = n * 4;

var starts: [n + 1]u32 = undefined;
var targets: [m]u32 = undefined;
var weights: [m]u32 = undefined;
var edges: [m]Edge = undefined;
var distance: [n]u32 = undefined;
var other: [n]u32 = undefined;
var room: [n * 2 + 2]u32 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

/// Relax every edge until a sweep changes nothing. Correct whatever the weights are, and slow.
fn untilNothingChanges(graph: Graph, source: u32, out: []u32) usize {
    @memset(out, g.far);
    out[source] = 0;
    var sweeps: usize = 0;
    while (true) {
        sweeps += 1;
        var changed = false;
        for (0..graph.count()) |v| {
            if (out[v] == g.far) continue;
            const e = graph.edgesFrom(@intCast(v));
            for (e.to, e.w) |w, cost| {
                if (out[v] + cost < out[w]) {
                    out[w] = out[v] + cost;
                    changed = true;
                }
            }
        }
        if (!changed) return sweeps;
    }
}

/// Count hops, ignoring the weights: what step 19's search would answer.
fn countingSteps(graph: Graph, source: u32, out: []u32, queue: []u32) void {
    @memset(out, g.far);
    out[source] = 0;
    queue[0] = source;
    var head: usize = 0;
    var tail: usize = 1;
    while (head < tail) {
        const v = queue[head];
        head += 1;
        for (graph.edgesFrom(v).to) |w| {
            if (out[w] != g.far) continue;
            out[w] = out[v] + 1;
            queue[tail] = w;
            tail += 1;
        }
    }
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // A grid where most moves are free and a few cost 1: the shape of every "fewest walls to break" problem.
    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    var count: usize = 0;
    for (0..side) |y| for (0..side) |x| {
        const here: u32 = @intCast(y * side + x);
        if (x + 1 < side) {
            const w = if (r.uintLessThan(u8, 100) < 70) @as(u32, 1) else 0;
            edges[count] = .{ .from = here, .to = here + 1, .weight = w };
            edges[count + 1] = .{ .from = here + 1, .to = here, .weight = w };
            count += 2;
        }
        if (y + 1 < side) {
            const w = if (r.uintLessThan(u8, 100) < 70) @as(u32, 1) else 0;
            edges[count] = .{ .from = here, .to = here + side, .weight = w };
            edges[count + 1] = .{ .from = here + side, .to = here, .weight = w };
            count += 2;
        }
    };

    try out.print("built in {s}, a {d}x{d} grid: {d} nodes, {d} edges, 70% of them costing 1\n\n", .{
        @tagName(builtin.mode), side, side, n, count,
    });
    const graph = Graph.build(&starts, targets[0..count], weights[0..count], edges[0..count]);

    // #region speed
    var started = std.Io.Clock.now(.awake, init.io);
    zo.zeroOneBfs(graph, 0, &distance, &room);
    const deque_ns = nowNs(init.io, started);

    try out.print("0-1 search with a deque   {d:>9.2} ms\n", .{@as(f64, @floatFromInt(deque_ns)) / 1e6});
    try out.print("  corner to corner costs {d}, over a path of at least {d} moves\n", .{
        distance[n - 1], 2 * (side - 1),
    });
    try out.print("  {d:.0} million nodes and edges a second, and not one comparison of distances\n\n", .{
        @as(f64, @floatFromInt(n + count)) / (@as(f64, @floatFromInt(deque_ns)) / 1e9) / 1e6,
    });
    // #endregion speed

    // #region against
    // The same answer the slow way, on a quarter of the grid so it finishes.
    const small = 150 * 150;
    var small_count: usize = 0;
    for (0..150) |y| for (0..150) |x| {
        const here: u32 = @intCast(y * 150 + x);
        if (x + 1 < 150) {
            const w = if (r.uintLessThan(u8, 100) < 70) @as(u32, 1) else 0;
            edges[small_count] = .{ .from = here, .to = here + 1, .weight = w };
            edges[small_count + 1] = .{ .from = here + 1, .to = here, .weight = w };
            small_count += 2;
        }
        if (y + 1 < 150) {
            const w = if (r.uintLessThan(u8, 100) < 70) @as(u32, 1) else 0;
            edges[small_count] = .{ .from = here, .to = here + 150, .weight = w };
            edges[small_count + 1] = .{ .from = here + 150, .to = here, .weight = w };
            small_count += 2;
        }
    };
    const sg = Graph.build(starts[0 .. small + 1], targets[0..small_count], weights[0..small_count], edges[0..small_count]);

    started = std.Io.Clock.now(.awake, init.io);
    zo.zeroOneBfs(sg, 0, distance[0..small], &room);
    const fast_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    const sweeps = untilNothingChanges(sg, 0, other[0..small]);
    const slow_ns = nowNs(init.io, started);

    try out.print("on a 150x150 grid, against relaxing until nothing changes\n", .{});
    try out.print("  deque               {d:>9.3} ms\n", .{@as(f64, @floatFromInt(fast_ns)) / 1e6});
    try out.print("  relax until stable  {d:>9.3} ms, {d} sweeps\n", .{
        @as(f64, @floatFromInt(slow_ns)) / 1e6, sweeps,
    });
    try out.print("  same answer: {s}, deque {d:.0}x faster\n\n", .{
        if (std.mem.eql(u32, distance[0..small], other[0..small])) "yes" else "NO",
        @as(f64, @floatFromInt(slow_ns)) / @as(f64, @floatFromInt(fast_ns)),
    });
    // #endregion against

    // #region steps
    // And what counting steps would have said.
    countingSteps(sg, 0, other[0..small], room[0..small]);
    var worst: u32 = 0;
    var disagreements: usize = 0;
    for (distance[0..small], other[0..small]) |cheap, hops| {
        if (cheap != hops) disagreements += 1;
        worst = @max(worst, hops - @min(hops, cheap));
    }
    try out.print("counting steps instead disagrees on {d} of {d} nodes\n", .{ disagreements, small });
    try out.print("and overstates one of them by {d}: it counts moves, not what they cost.\n", .{worst});
    // #endregion steps
}

test "the deque and the slow sweep agree on a grid" {
    const s = 40;
    var count: usize = 0;
    var rng = std.Random.DefaultPrng.init(11);
    const r = rng.random();
    for (0..s) |y| for (0..s) |x| {
        const here: u32 = @intCast(y * s + x);
        if (x + 1 < s) {
            const w = r.uintLessThan(u32, 2);
            edges[count] = .{ .from = here, .to = here + 1, .weight = w };
            edges[count + 1] = .{ .from = here + 1, .to = here, .weight = w };
            count += 2;
        }
        if (y + 1 < s) {
            const w = r.uintLessThan(u32, 2);
            edges[count] = .{ .from = here, .to = here + s, .weight = w };
            edges[count + 1] = .{ .from = here + s, .to = here, .weight = w };
            count += 2;
        }
    };
    const graph = Graph.build(starts[0 .. s * s + 1], targets[0..count], weights[0..count], edges[0..count]);
    zo.zeroOneBfs(graph, 0, distance[0 .. s * s], &room);
    _ = untilNothingChanges(graph, 0, other[0 .. s * s]);
    try std.testing.expectEqualSlices(u32, other[0 .. s * s], distance[0 .. s * s]);
}
