//! Shortest paths when every edge costs 0 or 1, in one pass and without a heap.
//!
//! A plain queue works because each node enters it one layer further out than the last, so the queue is sorted by
//! distance without anyone sorting it. Give an edge a weight of 0 and that breaks: the node across it belongs in
//! the *current* layer, not the next one.
//!
//! The repair is as small as the damage. Use a deque: a 1-edge pushes to the back as before, and a 0-edge pushes
//! to the front. Taken at the distances they were *pushed with*, the deque then holds at most two values at any
//! moment, `d` then `d + 1`, so it is still sorted and each node is still finished the first time it is taken off.
//!
//! The distinction matters because the deque holds node numbers, not distances. A node already queued can have
//! its distance lowered before its entry comes off, so reading the deque's entries against the distances as they
//! are *now* can show three values, out of order. It is the insertion-time ordering the argument rests on, and
//! the stale entry is harmless: by the time it surfaces, the node is already settled nearer.
//!
//! That is a heap's job done by a queue with two ends - O(n + m) rather than O(m log n), with no comparisons.

const std = @import("std");
const g = @import("graph.zig");
const Graph = g.Graph;

// #region deque
/// A ring buffer with both ends open. It needs room for more than `n` entries, because a node can be pushed again
/// before the stale copy of it is taken off; `capacity` of `2 * n + 2` is always enough here.
pub const Deque = struct {
    items: []u32,
    head: usize,
    len: usize,

    pub fn init(items: []u32) Deque {
        return .{ .items = items, .head = 0, .len = 0 };
    }

    pub fn pushFront(self: *Deque, v: u32) void {
        std.debug.assert(self.len < self.items.len);
        self.head = (self.head + self.items.len - 1) % self.items.len;
        self.items[self.head] = v;
        self.len += 1;
    }

    pub fn pushBack(self: *Deque, v: u32) void {
        std.debug.assert(self.len < self.items.len);
        self.items[(self.head + self.len) % self.items.len] = v;
        self.len += 1;
    }

    pub fn popFront(self: *Deque) u32 {
        std.debug.assert(self.len > 0);
        const v = self.items[self.head];
        self.head = (self.head + 1) % self.items.len;
        self.len -= 1;
        return v;
    }
};
// #endregion deque

// #region search
/// Shortest distances from `source`, for a graph whose every weight is 0 or 1.
pub fn zeroOneBfs(graph: Graph, source: u32, distance: []u32, room: []u32) void {
    std.debug.assert(distance.len == graph.count() and room.len >= graph.count() * 2 + 2);
    for (graph.weights) |w| std.debug.assert(w == 0 or w == 1);

    @memset(distance, g.far);
    distance[source] = 0;

    var deque = Deque.init(room);
    deque.pushBack(source);

    while (deque.len > 0) {
        const v = deque.popFront();
        const e = graph.edgesFrom(v);
        for (e.to, e.w) |w, cost| {
            const through = distance[v] + cost;
            if (through >= distance[w]) continue;
            distance[w] = through;
            // A free edge keeps the node in the layer being drained; a paid one puts it in the next.
            if (cost == 0) deque.pushFront(w) else deque.pushBack(w);
        }
    }
}
// #endregion search

const testing = std.testing;
const Edge = g.Edge;

/// The obvious answer: relax every edge until a sweep changes nothing.
fn bruteDistances(graph: Graph, source: u32, out: []u32) void {
    @memset(out, g.far);
    out[source] = 0;
    var changed = true;
    while (changed) {
        changed = false;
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
    }
}

test "a worked example: the free detour beats the paid edge" {
    // 0 -> 3 costs 1. 0 -> 1 -> 2 -> 3 costs nothing at all.
    var starts: [5]u32 = undefined;
    var targets: [4]u32 = undefined;
    var weights: [4]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 3, .weight = 1 },
        .{ .from = 0, .to = 1, .weight = 0 },
        .{ .from = 1, .to = 2, .weight = 0 },
        .{ .from = 2, .to = 3, .weight = 0 },
    });
    var distance: [4]u32 = undefined;
    var room: [10]u32 = undefined;
    zeroOneBfs(graph, 0, &distance, &room);
    try testing.expectEqualSlices(u32, &[_]u32{ 0, 0, 0, 0 }, &distance);
}

test "counting steps would get this wrong" {
    // Two hops of 0 beat one hop of 1, so the cheapest route is also the longest in edges.
    var starts: [4]u32 = undefined;
    var targets: [3]u32 = undefined;
    var weights: [3]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 2, .weight = 1 },
        .{ .from = 0, .to = 1, .weight = 0 },
        .{ .from = 1, .to = 2, .weight = 0 },
    });
    var distance: [3]u32 = undefined;
    var room: [8]u32 = undefined;
    zeroOneBfs(graph, 0, &distance, &room);
    try testing.expectEqual(@as(u32, 0), distance[2]); // not 1, which is what one hop costs
}

test "a node nothing reaches stays far away" {
    var starts: [4]u32 = undefined;
    var targets: [1]u32 = undefined;
    var weights: [1]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{.{ .from = 0, .to = 1, .weight = 1 }});
    var distance: [3]u32 = undefined;
    var room: [8]u32 = undefined;
    zeroOneBfs(graph, 0, &distance, &room);
    try testing.expectEqual(g.far, distance[2]);
}

test "the deque wraps and still gives both ends back in order" {
    var items: [4]u32 = undefined;
    var d = Deque.init(&items);
    d.pushBack(1);
    d.pushBack(2);
    d.pushFront(0); // wraps the head to the end of the buffer
    try testing.expectEqual(@as(u32, 0), d.popFront());
    try testing.expectEqual(@as(u32, 1), d.popFront());
    d.pushFront(9);
    try testing.expectEqual(@as(u32, 9), d.popFront());
    try testing.expectEqual(@as(u32, 2), d.popFront());
    try testing.expectEqual(@as(usize, 0), d.len);
}

// #region cross
test "random 0-1 graphs agree with relaxing every edge until nothing changes" {
    const n = 12;
    var rng = std.Random.DefaultPrng.init(2020);
    const r = rng.random();

    for (0..800) |_| {
        var list: [n * n]Edge = undefined;
        var m: usize = 0;
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 22) {
                list[m] = .{ .from = @intCast(a), .to = @intCast(b), .weight = r.uintLessThan(u32, 2) };
                m += 1;
            }
        };

        var starts: [n + 1]u32 = undefined;
        var targets: [n * n]u32 = undefined;
        var weights: [n * n]u32 = undefined;
        const graph = Graph.build(&starts, targets[0..@max(m, 1)], weights[0..@max(m, 1)], list[0..m]);

        var want: [n]u32 = undefined;
        var got: [n]u32 = undefined;
        var room: [n * 2 + 2]u32 = undefined;
        for (0..n) |s| {
            bruteDistances(graph, @intCast(s), &want);
            zeroOneBfs(graph, @intCast(s), &got, &room);
            try testing.expectEqualSlices(u32, &want, &got);
        }
    }
}
// #endregion cross
