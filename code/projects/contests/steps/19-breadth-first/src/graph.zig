//! A graph laid out in two flat arrays, and breadth-first search over it.
//!
//! A list of neighbours per node, as a slice of slices, means one allocation per node and a pointer chase per
//! edge. Contest graphs are built once and read many times, so they are better stored the way a Fenwick tree is:
//! flat, with an index saying where each node's run begins. This is a compressed adjacency list, and it is the
//! shape every later step in this stage reuses.

const std = @import("std");

/// An edge as it is read in, before the graph is built.
pub const Edge = struct { from: u32, to: u32 };

// #region build
/// Nodes 0..count, with `starts` one longer than the node count: node `v`'s neighbours are
/// `targets[starts[v]..starts[v + 1]]`.
pub const Graph = struct {
    starts: []u32,
    targets: []u32,

    pub fn count(self: Graph) usize {
        return self.starts.len - 1;
    }

    pub fn neighbours(self: Graph, v: u32) []const u32 {
        return self.targets[self.starts[v]..self.starts[v + 1]];
    }

    /// Build in two passes: count each node's edges, turn the counts into starting offsets, then place the edges.
    ///
    /// The second pass walks `starts` forward as it fills, so after it every entry has been pushed to where the
    /// next node begins - which is why the offsets are copied back down at the end rather than recomputed.
    pub fn build(starts: []u32, targets: []u32, edges: []const Edge) Graph {
        const n = starts.len - 1;
        @memset(starts, 0);

        // Pass 1: how many edges leave each node, written one slot to the right.
        for (edges) |e| {
            std.debug.assert(e.from < n and e.to < n);
            starts[e.from + 1] += 1;
        }
        // Running total: now starts[v] is where v's run begins, and starts[n] is the edge count.
        for (1..n + 1) |v| starts[v] += starts[v - 1];

        // Pass 2: place each edge, advancing the node's cursor as it goes.
        const at: []u32 = starts[0..n];
        for (edges) |e| {
            targets[at[e.from]] = e.to;
            at[e.from] += 1;
        }
        // The cursors have each run up to the next node's start, so shift them back down.
        var v: usize = n;
        while (v > 0) : (v -= 1) starts[v] = starts[v - 1];
        starts[0] = 0;

        return .{ .starts = starts, .targets = targets[0..edges.len] };
    }
};
// #endregion build

// #region bfs
/// Steps from `source` to every node it can reach, or `unreachable_distance` where it cannot.
///
/// A queue, not a stack. Each node leaves the queue exactly once, and when it does, every node one step further
/// out is added behind it - so the queue holds nodes in order of distance and the first time a node is seen is by
/// a shortest path. That is the whole argument, and it only works because every edge costs the same.
pub const unreachable_distance: u32 = std.math.maxInt(u32);

pub fn breadthFirst(g: Graph, source: u32, distance: []u32, queue: []u32) void {
    std.debug.assert(distance.len == g.count() and queue.len >= g.count());
    @memset(distance, unreachable_distance);

    distance[source] = 0;
    queue[0] = source;
    var head: usize = 0;
    var tail: usize = 1;

    while (head < tail) {
        const v = queue[head];
        head += 1;
        for (g.neighbours(v)) |w| {
            if (distance[w] != unreachable_distance) continue; // already reached, by a path no longer than this
            distance[w] = distance[v] + 1;
            queue[tail] = w;
            tail += 1;
        }
    }
}
// #endregion bfs

const testing = std.testing;

/// The obvious answer: relax every edge until nothing changes. Slow, and hard to get wrong.
fn bruteDistances(g: Graph, source: u32, out: []u32) void {
    @memset(out, unreachable_distance);
    out[source] = 0;
    var changed = true;
    while (changed) {
        changed = false;
        for (0..g.count()) |v| {
            if (out[v] == unreachable_distance) continue;
            for (g.neighbours(@intCast(v))) |w| {
                if (out[v] + 1 < out[w]) {
                    out[w] = out[v] + 1;
                    changed = true;
                }
            }
        }
    }
}

test "a worked example: a line of four" {
    var starts: [5]u32 = undefined;
    var targets: [6]u32 = undefined;
    const g = Graph.build(&starts, &targets, &[_]Edge{
        .{ .from = 0, .to = 1 }, .{ .from = 1, .to = 2 }, .{ .from = 2, .to = 3 },
        .{ .from = 1, .to = 0 }, .{ .from = 2, .to = 1 }, .{ .from = 3, .to = 2 },
    });

    var distance: [4]u32 = undefined;
    var queue: [4]u32 = undefined;
    breadthFirst(g, 0, &distance, &queue);
    try testing.expectEqualSlices(u32, &[_]u32{ 0, 1, 2, 3 }, &distance);
}

test "the offsets come back down, so every node's run is its own" {
    var starts: [4]u32 = undefined;
    var targets: [4]u32 = undefined;
    const g = Graph.build(&starts, &targets, &[_]Edge{
        .{ .from = 0, .to = 1 }, .{ .from = 0, .to = 2 }, .{ .from = 2, .to = 0 }, .{ .from = 2, .to = 1 },
    });
    try testing.expectEqualSlices(u32, &[_]u32{ 0, 2, 2, 4 }, &starts);
    try testing.expectEqualSlices(u32, &[_]u32{ 1, 2 }, g.neighbours(0));
    try testing.expectEqualSlices(u32, &[_]u32{}, g.neighbours(1));
    try testing.expectEqualSlices(u32, &[_]u32{ 0, 1 }, g.neighbours(2));
}

test "a node nothing reaches keeps the unreachable marker" {
    var starts: [4]u32 = undefined;
    var targets: [1]u32 = undefined;
    const g = Graph.build(&starts, &targets, &[_]Edge{.{ .from = 0, .to = 1 }});
    var distance: [3]u32 = undefined;
    var queue: [3]u32 = undefined;
    breadthFirst(g, 0, &distance, &queue);
    try testing.expectEqual(@as(u32, 0), distance[0]);
    try testing.expectEqual(@as(u32, 1), distance[1]);
    try testing.expectEqual(unreachable_distance, distance[2]);
}

// #region cross
test "random graphs agree with relaxing every edge until nothing changes" {
    const n = 12;
    var rng = std.Random.DefaultPrng.init(404);
    const r = rng.random();

    for (0..500) |_| {
        var list: [n * n]Edge = undefined;
        var m: usize = 0;
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 18) {
                list[m] = .{ .from = @intCast(a), .to = @intCast(b) };
                m += 1;
            }
        };

        var starts: [n + 1]u32 = undefined;
        var targets: [n * n]u32 = undefined;
        const g = Graph.build(&starts, targets[0..@max(m, 1)], list[0..m]);

        var want: [n]u32 = undefined;
        var got: [n]u32 = undefined;
        var queue: [n]u32 = undefined;
        for (0..n) |s| {
            bruteDistances(g, @intCast(s), &want);
            breadthFirst(g, @intCast(s), &got, &queue);
            try testing.expectEqualSlices(u32, &want, &got);
        }
    }
}
// #endregion cross
