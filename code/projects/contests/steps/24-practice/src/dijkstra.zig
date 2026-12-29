//! Shortest paths for any non-negative weights, with a heap deciding what to settle next.
//!
//! A plain queue works for equal weights and a deque for weights of 0 and 1, because in both the next node to
//! finish is already at the front. With arbitrary weights it is not, and finding it is the whole problem: take
//! the unfinished node with the smallest distance, and it cannot improve later, because every other route to it
//! starts by leaving some node that is already at least as far away, and no edge subtracts.
//!
//! That argument is exactly where "non-negative" is used, and why step 22 exists.
//!
//! "The unfinished node with the smallest distance" is a job for a heap: `m` pushes and `m` pops of `log n` each,
//! so O(m log n).

const std = @import("std");
const g = @import("graph.zig");
const Graph = g.Graph;
const heap = @import("heap.zig");

pub const unreached: u64 = std.math.maxInt(u64);

// #region search
/// Shortest distances from `source`. Weights may be anything non-negative.
///
/// A node can be pushed more than once, because a shorter route to it may turn up before it is settled. Rather
/// than find and lower the old entry - which needs a heap that can be indexed - the stale copy is left in and
/// skipped when it surfaces. `room` must therefore hold one entry per edge, not one per node, **plus one for the
/// source**: the source is pushed whether or not the graph has any edges, so an edgeless graph with `room` sized
/// at zero trips `Heap.push`'s own assertion. `edges.len + 1` is always enough.
pub fn dijkstra(graph: Graph, source: u32, distance: []u64, room: []heap.Entry) void {
    std.debug.assert(distance.len == graph.count());
    @memset(distance, unreached);

    var h = heap.Heap.init(room);
    distance[source] = 0;
    h.push(.{ .distance = 0, .node = source });

    while (h.len > 0) {
        const top = h.pop();
        if (top.distance > distance[top.node]) continue; // a stale copy: this node is already settled nearer

        const e = graph.edgesFrom(top.node);
        for (e.to, e.w) |w, cost| {
            const through = top.distance + cost;
            if (through >= distance[w]) continue;
            distance[w] = through;
            h.push(.{ .distance = through, .node = w });
        }
    }
}
// #endregion search

const testing = std.testing;
const Edge = g.Edge;

/// Relax every edge until a sweep changes nothing.
fn bruteDistances(graph: Graph, source: u32, out: []u64) void {
    @memset(out, unreached);
    out[source] = 0;
    var changed = true;
    while (changed) {
        changed = false;
        for (0..graph.count()) |v| {
            if (out[v] == unreached) continue;
            const e = graph.edgesFrom(@intCast(v));
            for (e.to, e.w) |w, cost| {
                if (out[v] + cost < out[w]) {
                    out[w] = out[v] + cost;
                    changed = true;
                }
            }
        }
    }
}

test "a worked example: the cheap detour beats the dear edge" {
    var starts: [5]u32 = undefined;
    var targets: [4]u32 = undefined;
    var weights: [4]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 3, .weight = 10 },
        .{ .from = 0, .to = 1, .weight = 2 },
        .{ .from = 1, .to = 2, .weight = 3 },
        .{ .from = 2, .to = 3, .weight = 1 },
    });
    var distance: [4]u64 = undefined;
    var room: [8]heap.Entry = undefined;
    dijkstra(graph, 0, &distance, &room);
    try testing.expectEqualSlices(u64, &[_]u64{ 0, 2, 5, 6 }, &distance);
}

test "a node nothing reaches is left unreached" {
    var starts: [4]u32 = undefined;
    var targets: [1]u32 = undefined;
    var weights: [1]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{.{ .from = 0, .to = 1, .weight = 7 }});
    var distance: [3]u64 = undefined;
    var room: [4]heap.Entry = undefined;
    dijkstra(graph, 0, &distance, &room);
    try testing.expectEqual(unreached, distance[2]);
}

test "a stale entry is skipped rather than removed" {
    // 0->1 is 100 and 0->2->1 is 2, so node 1 is pushed at 100 and again at 2. The 100 must not undo the 2.
    var starts: [4]u32 = undefined;
    var targets: [3]u32 = undefined;
    var weights: [3]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 1, .weight = 100 },
        .{ .from = 0, .to = 2, .weight = 1 },
        .{ .from = 2, .to = 1, .weight = 1 },
    });
    var distance: [3]u64 = undefined;
    var room: [8]heap.Entry = undefined;
    dijkstra(graph, 0, &distance, &room);
    try testing.expectEqual(@as(u64, 2), distance[1]);
}

test "zero-weight edges are fine, and so are equal ones" {
    var starts: [4]u32 = undefined;
    var targets: [3]u32 = undefined;
    var weights: [3]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 1, .weight = 0 },
        .{ .from = 1, .to = 2, .weight = 0 },
        .{ .from = 0, .to = 2, .weight = 5 },
    });
    var distance: [3]u64 = undefined;
    var room: [8]heap.Entry = undefined;
    dijkstra(graph, 0, &distance, &room);
    try testing.expectEqualSlices(u64, &[_]u64{ 0, 0, 0 }, &distance);
}

// #region cross
test "random weighted graphs agree with relaxing every edge until nothing changes" {
    const n = 12;
    var rng = std.Random.DefaultPrng.init(777);
    const r = rng.random();

    for (0..600) |_| {
        var list: [n * n]Edge = undefined;
        var m: usize = 0;
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 25) {
                // Zero included on purpose: it is the weight the settling argument is tightest for.
                list[m] = .{ .from = @intCast(a), .to = @intCast(b), .weight = r.uintLessThan(u32, 50) };
                m += 1;
            }
        };

        var starts: [n + 1]u32 = undefined;
        var targets: [n * n]u32 = undefined;
        var weights: [n * n]u32 = undefined;
        const graph = Graph.build(&starts, targets[0..@max(m, 1)], weights[0..@max(m, 1)], list[0..m]);

        var want: [n]u64 = undefined;
        var got: [n]u64 = undefined;
        var room: [n * n + 1]heap.Entry = undefined;
        for (0..n) |s| {
            bruteDistances(graph, @intCast(s), &want);
            dijkstra(graph, @intCast(s), &got, &room);
            try testing.expectEqualSlices(u64, &want, &got);
        }
    }
}
// #endregion cross
