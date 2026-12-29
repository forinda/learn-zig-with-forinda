//! The minimum cut, read straight off a finished flow.
//!
//! A **cut** is a way of splitting the nodes into two sides with the source on one and the sink on the other.
//! Its cost is the total capacity of the edges crossing from the source's side to the sink's. The cheapest cut
//! is the network's real bottleneck: cut those edges and nothing gets through at all.
//!
//! Max-flow min-cut says the maximum flow equals the minimum cut, and the proof is two inequalities meeting.
//!
//! **Flow <= every cut.** Everything that reaches the sink crosses every cut at least once, and a cut's edges
//! cannot carry more than their capacity. So no flow can beat the cheapest cut.
//!
//! **Some cut <= the flow.** When the flow is maximum there is no route left with spare capacity, so the nodes
//! reachable from the source in the residual network do not include the sink. Take those nodes as the near side.
//! Every edge leaving it is saturated - or its far end would have been reachable - and every edge entering it
//! carries nothing - or the residual pointing back would have been reachable. So that cut's cost is exactly the
//! flow.
//!
//! The two together force equality, and the second half is also the algorithm: run the flow, then one search
//! over the residual network names the cut.

const std = @import("std");
const Network = @import("flow.zig").Network;

// #region reach
/// Mark every node reachable from the source along edges that still have spare capacity.
///
/// Run after the flow is maximum, this is the cheapest cut's near side.
pub fn reachable(net: Network, source: u32, near: []bool, queue: []u32) void {
    @memset(near, false);
    near[source] = true;
    queue[0] = source;
    var head: usize = 0;
    var tail: usize = 1;
    while (head < tail) {
        const v = queue[head];
        head += 1;
        var i = net.head[v];
        while (i >= 0) : (i = net.next[@intCast(i)]) {
            const e: usize = @intCast(i);
            const w = net.to[e];
            if (near[w] or net.capacity[e] <= 0) continue;
            near[w] = true;
            queue[tail] = w;
            tail += 1;
        }
    }
}
// #endregion reach

// #region cost
/// The total **original** capacity of the edges crossing from the near side to the far side.
///
/// It reads `original`, not the network's `capacity`, because the flow has spent the latter. An edge that was
/// capacity 7 and is now 0 still costs 7 to cut.
pub fn cutCost(net: Network, original: []const i64, near: []const bool) i64 {
    var total: i64 = 0;
    for (0..net.len) |e| {
        if (e % 2 == 1) continue; // residuals are not edges of the original network
        const from = net.to[e ^ 1];
        if (near[from] and !near[net.to[e]]) total += original[e];
    }
    return total;
}
// #endregion cost

const testing = std.testing;

fn Room(comptime n: usize, comptime m: usize) type {
    return struct {
        to: [m * 2]u32 = undefined,
        capacity: [m * 2]i64 = undefined,
        original: [m * 2]i64 = undefined,
        head: [n]i32 = undefined,
        next: [m * 2]i32 = undefined,
        came: [n]i32 = undefined,
        queue: [n]u32 = undefined,
        near: [n]bool = undefined,

        fn net(self: *@This()) Network {
            return Network.init(&self.to, &self.capacity, &self.head, &self.next);
        }
    };
}

test "the cut of a worked example names the bottleneck edges" {
    // 0 -> 1 (3), 0 -> 2 (2), 1 -> 3 (2), 2 -> 3 (3). The flow is 4; the cut is {1->3, 0->2} at 2 + 2.
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 3);
    net.add(0, 2, 2);
    net.add(1, 3, 2);
    net.add(2, 3, 3);
    @memcpy(&room.original, &room.capacity);

    const karp = @import("karp.zig");
    var searches: u32 = 0;
    const total = karp.maxFlow(net, 0, 3, &room.came, &room.queue, &searches);
    try testing.expectEqual(@as(i64, 4), total);

    reachable(net, 0, &room.near, &room.queue);
    try testing.expectEqual(total, cutCost(net, &room.original, &room.near));
    try testing.expect(room.near[0]);
    try testing.expect(!room.near[3]); // the sink is never on the near side of a finished flow
}

// #region cross
test "on random networks the cut equals the flow, and equals the best of every split" {
    const n = 7;
    var rng = std.Random.DefaultPrng.init(31337);
    const r = rng.random();
    const karp = @import("karp.zig");

    for (0..500) |_| {
        var cap: [n][n]i64 = undefined;
        for (&cap) |*row| @memset(row, 0);
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 35) cap[a][b] = r.intRangeAtMost(i64, 1, 9);
        };

        var room = Room(n, n * n){};
        var net = room.net();
        for (0..n) |a| for (0..n) |b| {
            if (cap[a][b] > 0) net.add(@intCast(a), @intCast(b), cap[a][b]);
        };
        @memcpy(room.original[0..net.len], room.capacity[0..net.len]);

        var searches: u32 = 0;
        const total = karp.maxFlow(net, 0, n - 1, &room.came, &room.queue, &searches);

        reachable(net, 0, &room.near, &room.queue);
        const cut = cutCost(net, &room.original, &room.near);

        // The cut this names costs exactly the flow...
        try testing.expectEqual(total, cut);
        // ...the sink is on the far side...
        try testing.expect(!room.near[n - 1]);
        // ...and no other split is cheaper.
        var best: i64 = std.math.maxInt(i64);
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << n)) : (mask += 1) {
            if (mask & 1 == 0) continue;
            if (mask & (@as(u32, 1) << (n - 1)) != 0) continue;
            var sum: i64 = 0;
            for (0..n) |a| for (0..n) |b| {
                const a_near = mask & (@as(u32, 1) << @intCast(a)) != 0;
                const b_near = mask & (@as(u32, 1) << @intCast(b)) != 0;
                if (a_near and !b_near) sum += cap[a][b];
            };
            best = @min(best, sum);
        }
        try testing.expectEqual(best, cut);
    }
}
// #endregion cross

// #region saturated
test "every edge leaving the near side is saturated, and every edge entering it carries nothing" {
    // This is the proof's second half, checked rather than argued.
    const n = 8;
    var rng = std.Random.DefaultPrng.init(4242);
    const r = rng.random();
    const karp = @import("karp.zig");

    for (0..300) |_| {
        var room = Room(n, n * n){};
        var net = room.net();
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 30) {
                net.add(@intCast(a), @intCast(b), r.intRangeAtMost(i64, 1, 9));
            }
        };
        @memcpy(room.original[0..net.len], room.capacity[0..net.len]);

        var searches: u32 = 0;
        _ = karp.maxFlow(net, 0, n - 1, &room.came, &room.queue, &searches);
        reachable(net, 0, &room.near, &room.queue);

        for (0..net.len) |e| {
            if (e % 2 == 1) continue;
            const from = net.to[e ^ 1];
            const to = net.to[e];
            if (room.near[from] and !room.near[to]) {
                try testing.expectEqual(@as(i64, 0), net.capacity[e]); // saturated
            }
            if (!room.near[from] and room.near[to]) {
                try testing.expectEqual(@as(i64, 0), net.capacity[e ^ 1]); // carries nothing
            }
        }
    }
}
// #endregion saturated
