//! Turning problems that are not about pipes into flow networks.
//!
//! The algorithms are finished. What is left is the part that decides whether you solve the problem at all:
//! recognising the shape. Four moves cover most of it, and each is a way of making a *constraint* into a
//! *capacity* - because a capacity is the only kind of limit a flow network can express.

const std = @import("std");
const Network = @import("flow.zig").Network;

// #region split
/// **Move 1: a limit on a node, not an edge.**
///
/// A flow network limits edges. When the problem limits a node - a machine that handles 5 jobs, a junction
/// that passes 20 cars - split it in two: `v_in` and `v_out`, joined by one edge of that capacity. Everything
/// that pointed at `v` now points at `v_in`, everything leaving leaves `v_out`, and the only way across is
/// through the limit.
///
/// With `n` original nodes, `v_in` is `v` and `v_out` is `v + n`.
pub fn splitNode(net: *Network, v: u32, n: u32, limit: i64) void {
    net.add(v, v + n, limit);
}

/// An edge of the original graph, after the split: it must leave `from`'s out-half and enter `to`'s in-half.
pub fn splitEdge(net: *Network, from: u32, to: u32, n: u32, cap: i64) void {
    net.add(from + n, to, cap);
}
// #endregion split

// #region many
/// **Move 2: many sources, or many sinks.**
///
/// Flow runs from one source to one sink. When the problem has several of each - three warehouses supplying
/// five shops - add a **super source** joined to every real source, with each edge carrying that source's
/// supply, and a **super sink** every real sink points at, with each edge carrying that sink's demand.
///
/// Then one flow answers it, and whether every demand can be met is just a question of whether the flow fills
/// the super sink's edges.
pub fn addSupply(net: *Network, super_source: u32, source: u32, supply: i64) void {
    net.add(super_source, source, supply);
}

pub fn addDemand(net: *Network, sink: u32, super_sink: u32, demand: i64) void {
    net.add(sink, super_sink, demand);
}

/// Whether every demand was met: every edge into the super sink is saturated.
pub fn allDemandsMet(net: Network, super_sink: u32) bool {
    for (0..net.len) |e| {
        if (e % 2 == 1) continue;
        if (net.to[e] == super_sink and net.capacity[e] > 0) return false;
    }
    return true;
}
// #endregion many

// #region states
/// **Move 3: the problem carries a state, so put the state in the node.**
///
/// This is stage 4's one-edge-free trick again. When a route may use something at most `k` times, make `k + 1`
/// copies of every node, and let the thing being counted move between copies. The state stops being extra
/// bookkeeping and becomes part of where you are.
///
/// Here: `copies` copies of `n` nodes, so node `v` in copy `c` is `c * n + v`.
pub fn inCopy(n: u32, copy: u32, v: u32) u32 {
    return copy * n + v;
}
// #endregion states

const testing = std.testing;
const karp = @import("karp.zig");

fn Room(comptime nodes: usize, comptime m: usize) type {
    return struct {
        to: [m * 2]u32 = undefined,
        capacity: [m * 2]i64 = undefined,
        head: [nodes]i32 = undefined,
        next: [m * 2]i32 = undefined,
        came: [nodes]i32 = undefined,
        queue: [nodes]u32 = undefined,

        fn net(self: *@This()) Network {
            return Network.init(&self.to, &self.capacity, &self.head, &self.next);
        }
    };
}

// #region nodetest
test "a node limit really does limit, where an edge limit would not" {
    // Three routes from 0 to 3, all through node 1, which can only pass 2.
    // Node 1 is split into 1 and 1 + n; the three routes share the single 1 -> 1+n edge.
    const n = 4;
    var room = Room(n * 2, 8){};
    var net = room.net();

    splitNode(&net, 0, n, 100); // the source passes everything
    splitNode(&net, 1, n, 2); // the limit being tested
    splitNode(&net, 2, n, 100);
    splitNode(&net, 3, n, 100);

    splitEdge(&net, 0, 1, n, 10);
    splitEdge(&net, 1, 2, n, 10);
    splitEdge(&net, 2, 3, n, 10);
    splitEdge(&net, 1, 3, n, 10);

    var searches: u32 = 0;
    // Source is node 0's in-half, sink is node 3's out-half.
    const total = karp.maxFlow(net, 0, 3 + n, &room.came, &room.queue, &searches);
    try testing.expectEqual(@as(i64, 2), total);
}
// #endregion nodetest

test "without the split, the same graph passes 10" {
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 10);
    net.add(1, 2, 10);
    net.add(2, 3, 10);
    net.add(1, 3, 10);
    var searches: u32 = 0;
    try testing.expectEqual(@as(i64, 10), karp.maxFlow(net, 0, 3, &room.came, &room.queue, &searches));
}

// #region supplytest
test "three warehouses and two shops: the demands are met only when the supply reaches" {
    // Warehouses 1, 2, 3 supply 4, 4, 4. Shops 4, 5 demand 6 and 5. Total supply 12, total demand 11.
    // Whether it works depends on which warehouse can reach which shop.
    const n = 8; // 0 super source, 1..3 warehouses, 4..5 shops, 6 super sink
    var room = Room(n, 10){};
    var net = room.net();
    addSupply(&net, 0, 1, 4);
    addSupply(&net, 0, 2, 4);
    addSupply(&net, 0, 3, 4);
    net.add(1, 4, 10);
    net.add(2, 4, 10);
    net.add(2, 5, 10);
    net.add(3, 5, 10);
    addDemand(&net, 4, 6, 6);
    addDemand(&net, 5, 6, 5);

    var searches: u32 = 0;
    const total = karp.maxFlow(net, 0, 6, &room.came, &room.queue, &searches);
    try testing.expectEqual(@as(i64, 11), total);
    try testing.expect(allDemandsMet(net, 6));
}

test "and when one shop cannot be reached by enough warehouses, the flow says so" {
    // Same, but shop 4 can only be reached by warehouse 1, which supplies 4 against a demand of 6.
    const n = 8;
    var room = Room(n, 10){};
    var net = room.net();
    addSupply(&net, 0, 1, 4);
    addSupply(&net, 0, 2, 4);
    addSupply(&net, 0, 3, 4);
    net.add(1, 4, 10);
    net.add(2, 5, 10);
    net.add(3, 5, 10);
    addDemand(&net, 4, 6, 6);
    addDemand(&net, 5, 6, 5);

    var searches: u32 = 0;
    const total = karp.maxFlow(net, 0, 6, &room.came, &room.queue, &searches);
    try testing.expectEqual(@as(i64, 9), total); // 4 to shop 4, 5 to shop 5
    try testing.expect(!allDemandsMet(net, 6));
}
// #endregion supplytest

// #region crosstest
test "the node-split model agrees with brute force on random small graphs" {
    // The check that matters: does splitting really express "this node passes at most k"?
    // Brute force here means trying every way of routing whole units and respecting the node limits.
    const n = 5;
    var rng = std.Random.DefaultPrng.init(606);
    const r = rng.random();

    for (0..400) |_| {
        var edge: [n][n]bool = undefined;
        for (&edge) |*row| @memset(row, false);
        for (0..n) |a| for (0..n) |b| {
            if (a != b) edge[a][b] = r.uintLessThan(u8, 100) < 45;
        };
        // No direct source-to-sink edge: with one, no set of the *other* nodes can separate them, so the
        // node-cut bound this is checked against does not apply. That is Menger's theorem's precondition,
        // not a convenience - and leaving it out was what made this test fail the first time it ran.
        edge[0][n - 1] = false;

        var limit: [n]i64 = undefined;
        for (&limit) |*l| l.* = r.intRangeAtMost(i64, 0, 3);
        limit[0] = 99; // the source and sink pass everything
        limit[n - 1] = 99;

        var room = Room(n * 2, n * n + n){};
        var net = room.net();
        for (0..n) |v| splitNode(&net, @intCast(v), n, limit[v]);
        for (0..n) |a| for (0..n) |b| {
            if (edge[a][b]) splitEdge(&net, @intCast(a), @intCast(b), n, 99);
        };
        var searches: u32 = 0;
        const total = karp.maxFlow(net, 0, n - 1 + n, &room.came, &room.queue, &searches);

        // Independently: the cheapest set of nodes whose removal separates source from sink. By Menger's
        // theorem the flow equals the sum of their limits, so this is a different argument for the same
        // number rather than a second copy of the same algorithm.
        var best: i64 = std.math.maxInt(i64);
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << n)) : (mask += 1) {
            if (!disconnects(edge, n, mask)) continue;
            var sum: i64 = 0;
            for (0..n) |v| {
                if (mask & (@as(u32, 1) << @intCast(v)) != 0) sum += limit[v];
            }
            best = @min(best, sum);
        }
        try testing.expectEqual(best, total);
    }
}

/// Does removing the nodes in `mask` leave no route from 0 to n-1?
fn disconnects(edge: [5][5]bool, n: usize, mask: u32) bool {
    if (mask & 1 != 0 or mask & (@as(u32, 1) << @intCast(n - 1)) != 0) return false;
    var seen = std.mem.zeroes([5]bool);
    var stack: [5]usize = undefined;
    var top: usize = 1;
    stack[0] = 0;
    seen[0] = true;
    while (top > 0) {
        top -= 1;
        const v = stack[top];
        for (0..n) |w| {
            if (!edge[v][w] or seen[w]) continue;
            if (mask & (@as(u32, 1) << @intCast(w)) != 0) continue; // removed
            seen[w] = true;
            stack[top] = w;
            top += 1;
        }
    }
    return !seen[n - 1];
}
// #endregion crosstest
