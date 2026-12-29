//! Every pair of nodes at once, in three loops and no data structure at all.
//!
//! Running Dijkstra from each of n sources answers the same question, and for a sparse graph it is faster. What
//! this buys instead is a different shape: a dense matrix, no heap, no adjacency list, and an inner loop so
//! simple the machine runs it far faster than its O(n^3) suggests.
//!
//! The idea is one sentence. Let the nodes 0..k be the only ones a path may pass *through*, and grow k by one at
//! a time. Allowing node k as well can only help a pair in one way: going to k, then on from k. So the kth round
//! asks, of every pair, whether that detour is shorter.
//!
//! The loop order follows from that, and it is the thing to get right: k must be outermost. With k inside, a
//! round would use values that already allow detours it has not sanctioned yet.

const std = @import("std");

/// Big enough to mean "no route", small enough that adding two together cannot overflow.
pub const far: i64 = std.math.maxInt(i64) / 4;

// #region rounds
/// `d` is an `n` by `n` matrix in row-major order: `d[a * n + b]` is the best known cost from `a` to `b`, which
/// starts as the edge between them, `0` on the diagonal, and `far` where there is nothing.
///
/// Both legs of the detour are checked against `far` before anything is added. With negative edges that is not
/// tidiness: a negative first leg plus a `far` second leg is *less* than `far`, so adding first would write
/// `far - 1` into a pair with no route and call it reachable.
pub fn floydWarshall(n: usize, d: []i64) void {
    std.debug.assert(d.len == n * n);
    for (0..n) |k| {
        for (0..n) |a| {
            const toK = d[a * n + k];
            if (toK >= far) continue; // a cannot reach k, so no detour through k exists
            for (0..n) |b| {
                const fromK = d[k * n + b];
                if (fromK >= far) continue; // k cannot reach b, so there is no detour to add
                const through = toK + fromK;
                if (through < d[a * n + b]) d[a * n + b] = through;
            }
        }
    }
}
// #endregion rounds

/// A negative cycle shows as a node that can get back to itself for less than nothing.
pub fn hasNegativeCycle(n: usize, d: []const i64) bool {
    for (0..n) |v| {
        if (d[v * n + v] < 0) return true;
    }
    return false;
}

/// Set up the matrix: zero on the diagonal, `far` everywhere else.
pub fn blank(n: usize, d: []i64) void {
    @memset(d, far);
    for (0..n) |v| d[v * n + v] = 0;
}

const testing = std.testing;

test "a worked example: the detour is found" {
    // 0->1 is 1, 1->2 is 2, and 0->2 direct is 9. The answer for 0->2 is 3.
    const n = 3;
    var d: [n * n]i64 = undefined;
    blank(n, &d);
    d[0 * n + 1] = 1;
    d[1 * n + 2] = 2;
    d[0 * n + 2] = 9;

    floydWarshall(n, &d);
    try testing.expectEqual(@as(i64, 3), d[0 * n + 2]);
    try testing.expectEqual(@as(i64, 1), d[0 * n + 1]);
    try testing.expectEqual(far, d[2 * n + 0]); // one-way edges, so there is no way back
}

test "the diagonal stays zero when no cycle is negative" {
    const n = 3;
    var d: [n * n]i64 = undefined;
    blank(n, &d);
    d[0 * n + 1] = 5;
    d[1 * n + 2] = 5;
    d[2 * n + 0] = 5;
    floydWarshall(n, &d);
    try testing.expect(!hasNegativeCycle(n, &d));
    for (0..n) |v| try testing.expectEqual(@as(i64, 0), d[v * n + v]);
}

test "a negative cycle turns the diagonal negative" {
    const n = 3;
    var d: [n * n]i64 = undefined;
    blank(n, &d);
    d[0 * n + 1] = 1;
    d[1 * n + 2] = -3;
    d[2 * n + 0] = 1;
    floydWarshall(n, &d);
    try testing.expect(hasNegativeCycle(n, &d));
    try testing.expect(d[0 * n + 0] < 0);
}

// #region order
test "k must be the outer loop" {
    // The same matrix, with the loops nested the wrong way round, misses a two-step detour.
    const n = 4;
    var right: [n * n]i64 = undefined;
    var wrong: [n * n]i64 = undefined;
    blank(n, &right);
    // A chain 0 -> 3 -> 2 -> 1, so the best 0 -> 1 needs both intermediate nodes, visited in descending order.
    right[0 * n + 3] = 1;
    right[3 * n + 2] = 1;
    right[2 * n + 1] = 1;
    @memcpy(&wrong, &right);

    floydWarshall(n, &right);

    for (0..n) |a| for (0..n) |k| for (0..n) |b| {
        if (wrong[a * n + k] >= far) continue;
        const through = wrong[a * n + k] + wrong[k * n + b];
        if (through < wrong[a * n + b]) wrong[a * n + b] = through;
    };

    try testing.expectEqual(@as(i64, 3), right[0 * n + 1]);
    try testing.expect(wrong[0 * n + 1] > right[0 * n + 1]); // the wrong order never finds the full chain
}
// #endregion order

// #region cross
test "random graphs agree with running Bellman-Ford from every source" {
    const n = 9;
    var rng = std.Random.DefaultPrng.init(606);
    const r = rng.random();

    for (0..800) |_| {
        var d: [n * n]i64 = undefined;
        blank(n, &d);
        // Weights stay positive here: the all-pairs answer is only defined when no cycle is negative.
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 30) d[a * n + b] = r.intRangeAtMost(i64, 1, 20);
        };

        var want: [n * n]i64 = undefined;
        @memcpy(&want, &d);
        floydWarshall(n, &d);

        // Independently: relax every edge n times, from each source in turn.
        for (0..n) |s| {
            var best: [n]i64 = undefined;
            @memset(&best, far);
            best[s] = 0;
            for (0..n) |_| {
                for (0..n) |a| for (0..n) |b| {
                    if (best[a] == far or want[a * n + b] >= far or a == b) continue;
                    best[b] = @min(best[b], best[a] + want[a * n + b]);
                };
            }
            for (0..n) |t| try testing.expectEqual(best[t], d[s * n + t]);
        }
    }
}
// #endregion cross

test "a negative edge does not make an unreachable pair look reachable" {
    // 0->1 costs -1 and node 2 is isolated, so 0->2 has no route and must stay `far`. The second leg of the
    // detour through node 1 is `far` - the route 1->2 that does not exist - and -1 + far is less than far, so a
    // version that adds before checking stores `far - 1` and calls the pair reachable.
    const n = 3;
    var d: [n * n]i64 = undefined;
    blank(n, &d);
    d[0 * n + 1] = -1;
    floydWarshall(n, &d);
    try testing.expectEqual(far, d[0 * n + 2]);
    try testing.expectEqual(far, d[1 * n + 2]);
}
