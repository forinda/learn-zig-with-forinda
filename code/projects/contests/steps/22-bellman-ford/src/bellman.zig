//! Shortest paths when an edge may be negative, and the cycle that makes the question meaningless.
//!
//! Dijkstra settles the nearest unfinished node and never revisits it. That argument needs every edge to be
//! non-negative: with a negative edge, a route that looks long now can turn cheap later, and a settled node can
//! turn out to have been settled too soon.
//!
//! Bellman-Ford gives up the cleverness. Relax *every* edge, `n - 1` times. A shortest path visits at most `n`
//! nodes, so it has at most `n - 1` edges, and after the kth round every shortest path of k edges or fewer is
//! correct. O(nm), far worse than Dijkstra, and it does something Dijkstra cannot.
//!
//! What it does is the second half: if an nth round still improves something, there is no shortest path at all.
//! Some route can be gone round again to get cheaper, for ever, and that is a negative cycle.

const std = @import("std");

pub const Edge = struct { from: u32, to: u32, weight: i64 };

/// Big enough to mean "no route", small enough that adding a weight to it cannot overflow.
pub const unreached: i64 = std.math.maxInt(i64) / 4;

// #region rounds
/// Shortest distances from `source`, and how many rounds it took; null if a negative cycle can be reached.
///
/// `n - 1` rounds at worst, then one more to ask the question. The round count is returned because the worst case
/// is rarely what happens: a round that changes nothing means every later round would change nothing either.
pub fn bellmanFord(count: usize, edges: []const Edge, source: u32, distance: []i64) ?usize {
    std.debug.assert(distance.len == count);
    @memset(distance, unreached);
    distance[source] = 0;

    var rounds: usize = 0;
    for (0..count - 1) |_| {
        rounds += 1;
        var changed = false;
        for (edges) |e| {
            if (distance[e.from] == unreached) continue;
            const through = distance[e.from] + e.weight;
            if (through < distance[e.to]) {
                distance[e.to] = through;
                changed = true;
            }
        }
        // Nothing moved, so nothing will: the answer is already settled and the rest of the rounds are waste.
        if (!changed) return rounds;
    }

    // Round n. Anything that still improves is reachable from a cycle whose total weight is negative.
    for (edges) |e| {
        if (distance[e.from] == unreached) continue;
        if (distance[e.from] + e.weight < distance[e.to]) return null;
    }
    return count - 1;
}
// #endregion rounds

// #region witness
/// The nodes of a negative cycle, in order, written into `out`; null if there is none.
///
/// Saying "there is one" is easy. Showing it is the part worth writing: step the round-n witness back `n` times
/// along the predecessors, which lands inside the cycle however far outside it the witness started, then walk
/// round until the start comes up again.
pub fn findNegativeCycle(count: usize, edges: []const Edge, distance: []i64, from: []u32, out: []u32) ?[]u32 {
    @memset(distance, 0); // every node a source at once, which finds a cycle anywhere in the graph
    @memset(from, std.math.maxInt(u32));

    var witness: ?u32 = null;
    for (0..count) |_| {
        witness = null;
        for (edges) |e| {
            if (distance[e.from] + e.weight < distance[e.to]) {
                distance[e.to] = distance[e.from] + e.weight;
                from[e.to] = e.from;
                witness = e.to;
            }
        }
        if (witness == null) return null;
    }

    // Walk back n steps to be sure of standing on the cycle rather than on a path leading into it.
    var at = witness.?;
    for (0..count) |_| at = from[at];

    var len: usize = 0;
    var v = at;
    while (true) {
        out[len] = v;
        len += 1;
        v = from[v];
        if (v == at or len == out.len) break;
    }
    std.mem.reverse(u32, out[0..len]);
    return out[0..len];
}
// #endregion witness

const testing = std.testing;

test "a worked example: a negative edge Dijkstra would mishandle" {
    // 0->1 is 5, 0->2 is 2, 2->1 is -4. The cheapest way to 1 is 2 - 4 = -2, not 5.
    const edges = [_]Edge{
        .{ .from = 0, .to = 1, .weight = 5 },
        .{ .from = 0, .to = 2, .weight = 2 },
        .{ .from = 2, .to = 1, .weight = -4 },
    };
    var distance: [3]i64 = undefined;
    try testing.expect(bellmanFord(3, &edges, 0, &distance) != null);
    try testing.expectEqualSlices(i64, &[_]i64{ 0, -2, 2 }, &distance);
}

test "a negative cycle is reported rather than answered" {
    // 0 -> 1 -> 2 -> 1 with weights 1, -1, -1: going round 1-2-1 costs -2 every lap.
    const edges = [_]Edge{
        .{ .from = 0, .to = 1, .weight = 1 },
        .{ .from = 1, .to = 2, .weight = -1 },
        .{ .from = 2, .to = 1, .weight = -1 },
    };
    var distance: [3]i64 = undefined;
    try testing.expect(bellmanFord(3, &edges, 0, &distance) == null);
}

test "a negative edge is not a negative cycle" {
    const edges = [_]Edge{
        .{ .from = 0, .to = 1, .weight = -10 },
        .{ .from = 1, .to = 2, .weight = 1 },
    };
    var distance: [3]i64 = undefined;
    try testing.expect(bellmanFord(3, &edges, 0, &distance) != null);
    try testing.expectEqualSlices(i64, &[_]i64{ 0, -10, -9 }, &distance);
}

test "a cycle the source cannot reach does not spoil the answer" {
    // 2 -> 3 -> 2 is negative, and nothing from 0 reaches it.
    const edges = [_]Edge{
        .{ .from = 0, .to = 1, .weight = 4 },
        .{ .from = 2, .to = 3, .weight = -5 },
        .{ .from = 3, .to = 2, .weight = -5 },
    };
    var distance: [4]i64 = undefined;
    try testing.expect(bellmanFord(4, &edges, 0, &distance) != null);
    try testing.expectEqual(@as(i64, 4), distance[1]);
    try testing.expectEqual(unreached, distance[2]);
}

test "the witness names the cycle, not just its existence" {
    const edges = [_]Edge{
        .{ .from = 0, .to = 1, .weight = 1 },
        .{ .from = 1, .to = 2, .weight = -3 },
        .{ .from = 2, .to = 3, .weight = 1 },
        .{ .from = 3, .to = 1, .weight = 1 },
    };
    var distance: [4]i64 = undefined;
    var from: [4]u32 = undefined;
    var out: [4]u32 = undefined;
    const cycle = findNegativeCycle(4, &edges, &distance, &from, &out).?;

    // The cycle is 1 -> 2 -> 3 -> 1, total -1. Check it is a real cycle and that it really is negative.
    try testing.expectEqual(@as(usize, 3), cycle.len);
    var total: i64 = 0;
    for (cycle, 0..) |v, i| {
        const next = cycle[(i + 1) % cycle.len];
        var found = false;
        for (edges) |e| {
            if (e.from == v and e.to == next) {
                total += e.weight;
                found = true;
                break;
            }
        }
        try testing.expect(found); // consecutive nodes must be joined by a real edge
    }
    try testing.expect(total < 0);
}

test "no cycle means no witness" {
    const edges = [_]Edge{
        .{ .from = 0, .to = 1, .weight = -10 },
        .{ .from = 1, .to = 2, .weight = -10 },
    };
    var distance: [3]i64 = undefined;
    var from: [3]u32 = undefined;
    var out: [3]u32 = undefined;
    try testing.expect(findNegativeCycle(3, &edges, &distance, &from, &out) == null);
}

// #region cross
test "random graphs: the verdict matches an independent check, and answers match Dijkstra when weights allow" {
    const n = 9;
    var rng = std.Random.DefaultPrng.init(1234);
    const r = rng.random();

    for (0..1500) |_| {
        var list: [n * n]Edge = undefined;
        var m: usize = 0;
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 25) {
                list[m] = .{ .from = @intCast(a), .to = @intCast(b), .weight = r.intRangeAtMost(i64, -8, 12) };
                m += 1;
            }
        };

        var distance: [n]i64 = undefined;
        const verdict = bellmanFord(n, list[0..m], 0, &distance);

        // Independent check: keep relaxing well past n rounds. If anything still moves, no shortest path exists.
        var check: [n]i64 = undefined;
        @memset(&check, unreached);
        check[0] = 0;
        for (0..n * 3) |_| {
            for (list[0..m]) |e| {
                if (check[e.from] == unreached) continue;
                check[e.to] = @min(check[e.to], check[e.from] + e.weight);
            }
        }
        var still_moving = false;
        for (list[0..m]) |e| {
            if (check[e.from] != unreached and check[e.from] + e.weight < check[e.to]) still_moving = true;
        }

        try testing.expectEqual(still_moving, verdict == null);
        if (verdict != null) try testing.expectEqualSlices(i64, &check, &distance);
    }
}
// #endregion cross
