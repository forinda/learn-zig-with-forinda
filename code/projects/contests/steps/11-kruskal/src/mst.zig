//! The cheapest way to connect everything: a minimum spanning tree, built with disjoint sets.
//!
//! Kruskal's algorithm is what the last four steps were for. Sort every connection by cost, then walk the list
//! taking each one unless its two ends are already connected - which is exactly the question disjoint sets answer.

const std = @import("std");
const Sets = @import("sets.zig").Sets;

pub const Edge = struct { a: u32, b: u32, weight: i64 };

fn cheaperFirst(_: void, x: Edge, y: Edge) bool {
    return x.weight < y.weight;
}

// #region kruskal
/// The total weight of a minimum spanning tree, or null if the graph is not all one piece.
///
/// Sorting dominates: O(m log m) for the sort, then m disjoint-set operations which together cost almost nothing.
/// `edges` is reordered, and `parent` and `size` must be at least `count` long.
pub fn kruskal(edges: []Edge, count: usize, parent: []u32, size: []u32) ?i64 {
    const s = Sets.init(parent[0..count], size[0..count]);
    std.mem.sort(Edge, edges, {}, cheaperFirst);

    var total: i64 = 0;
    var taken: usize = 0;
    for (edges) |e| {
        if (s.connected(e.a, e.b)) continue; // both ends already joined: this one would make a cycle
        s.join(e.a, e.b);
        total += e.weight;
        taken += 1;
        if (taken == count - 1) break; // a tree over `count` items has exactly count - 1 edges
    }
    return if (taken == count - 1 or count <= 1) total else null;
}
// #endregion kruskal

// #region prim
/// The same answer by a different route, for checking Kruskal against.
///
/// Grow one tree from item 0, repeatedly taking the cheapest edge leaving it. No sorting and no disjoint sets, so
/// a disagreement between the two is unlikely to be the same mistake made twice. O(count * m), which is why it is
/// here to verify and not to use.
pub fn prim(edges: []const Edge, count: usize, inside: []bool) ?i64 {
    if (count == 0) return null;
    if (count == 1) return 0;
    @memset(inside[0..count], false);
    inside[0] = true;

    var total: i64 = 0;
    for (1..count) |_| {
        var best: ?Edge = null;
        for (edges) |e| {
            if (inside[e.a] == inside[e.b]) continue; // both in, or both out: this edge does not grow the tree
            if (best == null or e.weight < best.?.weight) best = e;
        }
        const take = best orelse return null; // nothing leaves the tree, so the graph is in pieces
        total += take.weight;
        inside[take.a] = true;
        inside[take.b] = true;
    }
    return total;
}
// #endregion prim

const testing = std.testing;

test "a worked example, small enough to check by hand" {
    // 0 --1-- 1 --2-- 2, plus a costly 0--2 of 5. The tree takes the 1 and the 2 and leaves the 5.
    var edges = [_]Edge{
        .{ .a = 0, .b = 1, .weight = 1 },
        .{ .a = 1, .b = 2, .weight = 2 },
        .{ .a = 0, .b = 2, .weight = 5 },
    };
    var p: [3]u32 = undefined;
    var z: [3]u32 = undefined;
    try testing.expectEqual(@as(?i64, 3), kruskal(&edges, 3, &p, &z));
}

test "the expensive edge is skipped even when it comes first in the input" {
    var edges = [_]Edge{
        .{ .a = 0, .b = 2, .weight = 5 },
        .{ .a = 0, .b = 1, .weight = 1 },
        .{ .a = 1, .b = 2, .weight = 2 },
    };
    var p: [3]u32 = undefined;
    var z: [3]u32 = undefined;
    try testing.expectEqual(@as(?i64, 3), kruskal(&edges, 3, &p, &z));
}

test "a graph in two pieces has no spanning tree" {
    var edges = [_]Edge{.{ .a = 0, .b = 1, .weight = 1 }};
    var p: [4]u32 = undefined;
    var z: [4]u32 = undefined;
    try testing.expectEqual(@as(?i64, null), kruskal(&edges, 4, &p, &z));

    var inside: [4]bool = undefined;
    try testing.expectEqual(@as(?i64, null), prim(&edges, 4, &inside));
}

test "one item needs no edges, and zero items have no tree" {
    var edges = [_]Edge{};
    var p: [1]u32 = undefined;
    var z: [1]u32 = undefined;
    var inside: [1]bool = undefined;
    try testing.expectEqual(@as(?i64, 0), kruskal(&edges, 1, &p, &z));
    try testing.expectEqual(@as(?i64, 0), prim(&edges, 1, &inside));
    try testing.expectEqual(@as(?i64, null), prim(&edges, 0, &inside));
}

test "repeated edges and self-loops change nothing" {
    var edges = [_]Edge{
        .{ .a = 0, .b = 0, .weight = -100 }, // a loop: both ends already connected, so never taken
        .{ .a = 0, .b = 1, .weight = 4 },
        .{ .a = 0, .b = 1, .weight = 4 }, // the same edge twice
        .{ .a = 1, .b = 2, .weight = 3 },
    };
    var p: [3]u32 = undefined;
    var z: [3]u32 = undefined;
    try testing.expectEqual(@as(?i64, 7), kruskal(&edges, 3, &p, &z));
}

// #region cross
test "Kruskal and Prim agree on a thousand random graphs" {
    const n = 12;
    var edges: [40]Edge = undefined;
    var p: [n]u32 = undefined;
    var z: [n]u32 = undefined;
    var inside: [n]bool = undefined;

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    var agreed: usize = 0;
    var connected_cases: usize = 0;
    for (0..1000) |_| {
        const m = r.intRangeAtMost(usize, 0, edges.len);
        for (edges[0..m]) |*e| e.* = .{
            .a = r.intRangeLessThan(u32, 0, n),
            .b = r.intRangeLessThan(u32, 0, n),
            // Negative weights included: Kruskal does not care, and a tree must still span everything.
            .weight = r.intRangeAtMost(i64, -20, 20),
        };
        // Prim reads the edges as given; Kruskal sorts them, so Prim goes first.
        const by_prim = prim(edges[0..m], n, &inside);
        const by_kruskal = kruskal(edges[0..m], n, &p, &z);
        try testing.expectEqual(by_prim, by_kruskal);
        agreed += 1;
        if (by_prim != null) connected_cases += 1;
    }
    try testing.expectEqual(@as(usize, 1000), agreed);
    // If every random graph came out disconnected, the test would pass while checking almost nothing.
    try testing.expect(connected_cases > 100);
}
// #endregion cross
