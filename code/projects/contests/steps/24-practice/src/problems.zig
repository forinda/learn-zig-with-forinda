//! Reference solutions for the practice problems of stage 4.
//!
//! The structures are written already - graph.zig, heap.zig, dijkstra.zig, bellman.zig. What these exercise is
//! reading the weights off the problem and picking the algorithm that fits them, and then the two moves that
//! turn a shortest-path routine into an answer to something that was not asked as a shortest-path question.

const std = @import("std");
const g = @import("graph.zig");
const Graph = g.Graph;
const heap = @import("heap.zig");
const dij = @import("dijkstra.zig");
const bf = @import("bellman.zig");

/// Problem 1. Fewest moves on an unweighted graph. A queue, and nothing more.
pub fn fewestMoves(graph: Graph, source: u32, target: u32, distance: []u32, queue: []u32) ?u32 {
    @memset(distance, std.math.maxInt(u32));
    distance[source] = 0;
    queue[0] = source;
    var head: usize = 0;
    var tail: usize = 1;
    while (head < tail) {
        const v = queue[head];
        head += 1;
        if (v == target) return distance[v];
        for (graph.edgesFrom(v).to) |w| {
            if (distance[w] != std.math.maxInt(u32)) continue;
            distance[w] = distance[v] + 1;
            queue[tail] = w;
            tail += 1;
        }
    }
    return null;
}

/// Problem 2. Cheapest route with arbitrary non-negative tolls. Dijkstra.
pub fn cheapestRoute(graph: Graph, source: u32, target: u32, distance: []u64, room: []heap.Entry) ?u64 {
    dij.dijkstra(graph, source, distance, room);
    return if (distance[target] == dij.unreached) null else distance[target];
}

// #region widest
/// Problem 3. The route whose **narrowest** bridge is as wide as possible.
///
/// Not a sum at all, and that is the point: Dijkstra never needed addition. What it needs is that extending a
/// route cannot improve it, so settling the best unfinished node is safe. Widening a route by one more bridge
/// can only hold the width or lower it, which is the same guarantee, so the same loop works with `+` replaced by
/// `min` and "smallest" replaced by "largest".
pub fn widestRoute(graph: Graph, source: u32, target: u32, width: []u64, room: []heap.Entry) u64 {
    @memset(width, 0); // 0 = unreachable, because every real width is positive
    width[source] = std.math.maxInt(u64);

    var h = heap.Heap.init(room);
    h.push(.{ .distance = flip(width[source]), .node = source });

    while (h.len > 0) {
        const top = h.pop();
        const here = flip(top.distance);
        if (here < width[top.node]) continue; // stale

        const e = graph.edgesFrom(top.node);
        for (e.to, e.w) |w, bridge| {
            // Both sides widened to u64 before the min: a u32 here would be complemented at the wrong width.
            const through: u64 = @min(here, @as(u64, bridge));
            if (through <= width[w]) continue;
            width[w] = through;
            h.push(.{ .distance = flip(through), .node = w });
        }
    }
    return width[target];
}

/// The heap hands back its smallest entry, and this wants the largest width first, so widths go in complemented.
///
/// It takes and returns u64 on purpose. Complementing a u32 and un-complementing it as a u64 does not give the
/// value back - `~@as(u32, 9)` widened is not `~@as(u64, 9)` - and the walk then reads widths of about 1.8e19
/// and believes them. Naming the conversion is what stops the width arriving as the wrong type.
fn flip(w: u64) u64 {
    return ~w;
}
// #endregion widest

// #region doubled
/// Problem 4. Cheapest route where one edge may be taken free.
///
/// The trick is not a new algorithm but a new graph. Make two copies of every node - "no free edge used yet" and
/// "free edge already used" - and let each edge appear **three** times: at its real cost within each of the two
/// copies, and at zero cost from the first copy to the second. Then one ordinary Dijkstra over `2n` nodes answers
/// it, because the state the problem adds has become part of the node.
///
/// The paid edge inside the second copy is the one it is tempting to leave out, and leaving it out is not a
/// smaller graph but a different problem: travel would have to stop the moment the free edge was used. For
/// `0->1` costing 100 and `1->2` costing 1, taking the freebie on the first edge would then strand you at node 1.
///
/// Node `v` in the first copy is `v`; in the second it is `v + n`. `out` needs `3 * edges.len` entries.
pub fn buildDoubled(n: usize, edges: []const g.Edge, out: []g.Edge) []g.Edge {
    var at: usize = 0;
    for (edges) |e| {
        out[at] = e; // pay, staying in the first copy
        out[at + 1] = .{ .from = e.from + @as(u32, @intCast(n)), .to = e.to + @as(u32, @intCast(n)), .weight = e.weight };
        out[at + 2] = .{ .from = e.from, .to = e.to + @as(u32, @intCast(n)), .weight = 0 }; // use the freebie
        at += 3;
    }
    return out[0..at];
}

pub fn cheapestWithOneFree(graph: Graph, n: usize, source: u32, target: u32, distance: []u64, room: []heap.Entry) ?u64 {
    dij.dijkstra(graph, source, distance, room);
    // Either never needing the freebie, or having used it.
    const best = @min(distance[target], distance[target + n]);
    return if (best == dij.unreached) null else best;
}
// #endregion doubled

/// Problem 5. Does a round trip exist that leaves you better off than you started?
///
/// The question names no starting node, so every node is tried as the source. Bellman-Ford only relaxes edges it
/// can reach, so a run from node 0 alone misses a profitable loop sitting in another component entirely - and
/// "is there one anywhere" is what was asked. The textbook alternative is a super-source with a free edge to
/// every node, which is the same answer in one run instead of `n`; this way reuses step 22 untouched.
pub fn profitableLoop(count: usize, edges: []const bf.Edge, distance: []i64) bool {
    for (0..count) |source| {
        if (bf.bellmanFord(count, edges, @intCast(source), distance) == null) return true;
    }
    return false;
}

/// Problem 6. The two nodes that are furthest apart, over every pair. Floyd-Warshall's shape.
pub fn widestSeparation(n: usize, d: []i64) i64 {
    var worst: i64 = 0;
    for (0..n) |a| for (0..n) |b| {
        if (a != b and d[a * n + b] < far and d[a * n + b] > worst) worst = d[a * n + b];
    };
    return worst;
}

pub const far: i64 = std.math.maxInt(i64) / 4;

pub fn floydWarshall(n: usize, d: []i64) void {
    for (0..n) |k| for (0..n) |a| {
        const toK = d[a * n + k];
        if (toK >= far) continue;
        for (0..n) |b| {
            const fromK = d[k * n + b];
            if (fromK >= far) continue; // k cannot reach b, so there is no detour to add
            const through = toK + fromK;
            if (through < d[a * n + b]) d[a * n + b] = through;
        }
    };
}

const testing = std.testing;
const Edge = g.Edge;

test "problem 1: fewest moves, and null when there is no route" {
    var starts: [5]u32 = undefined;
    var targets: [3]u32 = undefined;
    var weights: [3]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 1, .weight = 1 },
        .{ .from = 1, .to = 2, .weight = 1 },
        .{ .from = 0, .to = 2, .weight = 1 },
    });
    var distance: [4]u32 = undefined;
    var queue: [4]u32 = undefined;
    try testing.expectEqual(@as(?u32, 1), fewestMoves(graph, 0, 2, &distance, &queue));
    try testing.expectEqual(@as(?u32, null), fewestMoves(graph, 0, 3, &distance, &queue));
}

test "problem 3: the widest route is not the cheapest one" {
    // 0 -> 1 -> 2 has widths 10 and 10; 0 -> 2 direct has width 3. The widest is 10, over the longer route.
    var starts: [4]u32 = undefined;
    var targets: [3]u32 = undefined;
    var weights: [3]u32 = undefined;
    const graph = Graph.build(&starts, &targets, &weights, &[_]Edge{
        .{ .from = 0, .to = 1, .weight = 10 },
        .{ .from = 1, .to = 2, .weight = 10 },
        .{ .from = 0, .to = 2, .weight = 3 },
    });
    var width: [3]u64 = undefined;
    var room: [8]heap.Entry = undefined;
    try testing.expectEqual(@as(u64, 10), widestRoute(graph, 0, 2, &width, &room));
    try testing.expectEqual(@as(u64, 0), widestRoute(graph, 2, 0, &width, &room)); // no way back
}

test "problem 3 agrees with trying every route on small graphs" {
    const n = 7;
    var rng = std.Random.DefaultPrng.init(808);
    const r = rng.random();

    for (0..600) |_| {
        var list: [n * n]Edge = undefined;
        var m: usize = 0;
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 30) {
                list[m] = .{ .from = @intCast(a), .to = @intCast(b), .weight = r.intRangeAtMost(u32, 1, 9) };
                m += 1;
            }
        };
        var starts: [n + 1]u32 = undefined;
        var targets: [n * n]u32 = undefined;
        var weights: [n * n]u32 = undefined;
        const graph = Graph.build(&starts, targets[0..@max(m, 1)], weights[0..@max(m, 1)], list[0..m]);

        // The obvious answer: widen by relaxing with min until nothing changes.
        var want: [n]u64 = undefined;
        @memset(&want, 0);
        want[0] = std.math.maxInt(u64);
        var changed = true;
        while (changed) {
            changed = false;
            for (list[0..m]) |e| {
                const through = @min(want[e.from], e.weight);
                if (through > want[e.to]) {
                    want[e.to] = through;
                    changed = true;
                }
            }
        }

        var got: [n]u64 = undefined;
        var room: [n * n + 1]heap.Entry = undefined;
        _ = widestRoute(graph, 0, 0, &got, &room);
        try testing.expectEqualSlices(u64, &want, &got);
    }
}

test "problem 4: one free edge, taken where it saves most" {
    // 0 -> 1 is 1, 1 -> 2 is 100. Taking 1 -> 2 free makes the trip cost 1.
    const base = [_]Edge{
        .{ .from = 0, .to = 1, .weight = 1 },
        .{ .from = 1, .to = 2, .weight = 100 },
    };
    var doubled: [6]Edge = undefined;
    const made = buildDoubled(3, &base, &doubled);

    var starts: [7]u32 = undefined;
    var targets: [6]u32 = undefined;
    var weights: [6]u32 = undefined;
    const graph = Graph.build(&starts, targets[0..made.len], weights[0..made.len], made);

    var distance: [6]u64 = undefined;
    var room: [16]heap.Entry = undefined;
    try testing.expectEqual(@as(?u64, 1), cheapestWithOneFree(graph, 3, 0, 2, &distance, &room));
}

test "problem 5: a loop that pays, and one that does not" {
    const pays = [_]bf.Edge{
        .{ .from = 0, .to = 1, .weight = 1 },
        .{ .from = 1, .to = 2, .weight = -5 },
        .{ .from = 2, .to = 1, .weight = 1 },
    };
    var distance: [3]i64 = undefined;
    try testing.expect(profitableLoop(3, &pays, &distance));

    const does_not = [_]bf.Edge{
        .{ .from = 0, .to = 1, .weight = 1 },
        .{ .from = 1, .to = 2, .weight = -1 },
        .{ .from = 2, .to = 1, .weight = 3 },
    };
    try testing.expect(!profitableLoop(3, &does_not, &distance));

    // The question names no starting node, so a loop nothing reaches from node 0 still counts. Bellman-Ford
    // from node 0 alone never relaxes either of these edges and reports no cycle.
    const away = [_]bf.Edge{
        .{ .from = 1, .to = 2, .weight = -2 },
        .{ .from = 2, .to = 1, .weight = 1 },
    };
    try testing.expect(profitableLoop(3, &away, &distance));
}

test "problem 6: a negative edge does not make an unreachable pair look reachable" {
    // 0->1 costs -1 and node 2 is isolated. The detour through node 1 adds a first leg of -1 to a second leg of
    // `far`, which is less than `far` - so adding before checking would mark 0->2 reachable and hand
    // `widestSeparation` a number near `far` as the answer.
    const n = 3;
    var d: [n * n]i64 = undefined;
    @memset(&d, far);
    for (0..n) |v| d[v * n + v] = 0;
    d[0 * n + 1] = -1;
    floydWarshall(n, &d);
    try testing.expectEqual(far, d[0 * n + 2]);
    try testing.expectEqual(@as(i64, 0), widestSeparation(n, &d));
}

test "problem 6: the furthest-apart pair" {
    const n = 3;
    var d: [n * n]i64 = undefined;
    @memset(&d, far);
    for (0..n) |v| d[v * n + v] = 0;
    d[0 * n + 1] = 2;
    d[1 * n + 2] = 3;
    floydWarshall(n, &d);
    try testing.expectEqual(@as(i64, 5), widestSeparation(n, &d)); // 0 to 2, the long way round
}
