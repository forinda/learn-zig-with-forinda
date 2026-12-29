//! Edmonds-Karp: the same augmenting-path algorithm, with the route chosen by a queue instead of a stack.
//!
//! Step 25 left a bound that mentions the capacities: O(E * F), where F is the flow's value. That is a strange
//! thing for a bound to depend on, because the capacities are the input's *values*, not its size - a graph with
//! five edges can carry a billion.
//!
//! One change removes them. Always augment along the shortest route with spare capacity, measured in edges,
//! which is what a breadth-first search finds. The bound becomes O(V * E^2): no capacity in it anywhere.
//!
//! Why it works, in one paragraph. Augmenting along a shortest route never shortens any node's distance from
//! the source, and each augmentation saturates at least one edge on that route. An edge can only come back
//! into play when its distance has grown, and a distance can grow at most V times, so each edge is saturated
//! O(V) times, giving O(V * E) augmentations of O(E) work each.

const std = @import("std");
const Network = @import("flow.zig").Network;

// #region search
/// Find a shortest route from source to sink with spare capacity, recording the edge used to reach each node.
///
/// Returns the bottleneck of that route, or 0 when none is left.
pub fn shortestAugment(net: Network, source: u32, sink: u32, came: []i32, queue: []u32) i64 {
    @memset(came, -1);
    came[source] = -2; // reached, but by no edge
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
            if (came[w] != -1 or net.capacity[e] <= 0) continue;
            came[w] = @intCast(e);
            if (w == sink) return walkBack(net, source, sink, came);
            queue[tail] = w;
            tail += 1;
        }
    }
    return 0;
}

/// Follow `came` back from the sink, find the route's bottleneck, then push it along every edge.
fn walkBack(net: Network, source: u32, sink: u32, came: []const i32) i64 {
    var bottleneck: i64 = std.math.maxInt(i64);
    var at = sink;
    while (at != source) {
        const e: usize = @intCast(came[at]);
        bottleneck = @min(bottleneck, net.capacity[e]);
        at = net.to[e ^ 1]; // the residual points back the way we came
    }

    at = sink;
    while (at != source) {
        const e: usize = @intCast(came[at]);
        net.push(e, bottleneck);
        at = net.to[e ^ 1];
    }
    return bottleneck;
}

/// Augment along shortest routes until none is left. Returns the flow, and writes the number of searches.
pub fn maxFlow(net: Network, source: u32, sink: u32, came: []i32, queue: []u32, searches: *u32) i64 {
    var total: i64 = 0;
    searches.* = 0;
    while (true) {
        const pushed = shortestAugment(net, source, sink, came, queue);
        searches.* += 1;
        if (pushed == 0) return total;
        total += pushed;
    }
}
// #endregion search

const testing = std.testing;

fn Room(comptime n: usize, comptime m: usize) type {
    return struct {
        to: [m * 2]u32 = undefined,
        capacity: [m * 2]i64 = undefined,
        head: [n]i32 = undefined,
        next: [m * 2]i32 = undefined,
        came: [n]i32 = undefined,
        queue: [n]u32 = undefined,
        seen: [n]bool = undefined,

        fn net(self: *@This()) Network {
            return Network.init(&self.to, &self.capacity, &self.head, &self.next);
        }
    };
}

test "the same worked example as step 25" {
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 3);
    net.add(0, 2, 2);
    net.add(1, 3, 2);
    net.add(2, 3, 3);
    var searches: u32 = 0;
    try testing.expectEqual(@as(i64, 4), maxFlow(net, 0, 3, &room.came, &room.queue, &searches));
}

test "the residual edge still lets a first choice be taken back" {
    var room = Room(4, 5){};
    var net = room.net();
    net.add(0, 1, 1);
    net.add(0, 2, 1);
    net.add(1, 2, 1);
    net.add(1, 3, 1);
    net.add(2, 3, 1);
    var searches: u32 = 0;
    try testing.expectEqual(@as(i64, 2), maxFlow(net, 0, 3, &room.came, &room.queue, &searches));
}

// #region shortest
test "the route found really is the shortest one with spare capacity" {
    // 0 -> 3 direct (capacity 1), and 0 -> 1 -> 2 -> 3 (capacity 5). The queue must take the direct edge
    // first, so the first push is 1 even though the long route carries more.
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 5);
    net.add(1, 2, 5);
    net.add(2, 3, 5);
    net.add(0, 3, 1);
    var came: [4]i32 = undefined;
    var queue: [4]u32 = undefined;
    try testing.expectEqual(@as(i64, 1), shortestAugment(net, 0, 3, &came, &queue));
    _ = &room;
}
// #endregion shortest

test "no route at all is a flow of zero, found in one search" {
    var room = Room(3, 1){};
    var net = room.net();
    net.add(0, 1, 5);
    var searches: u32 = 0;
    try testing.expectEqual(@as(i64, 0), maxFlow(net, 0, 2, &room.came, &room.queue, &searches));
    try testing.expectEqual(@as(u32, 1), searches);
}

// #region cross
test "random networks agree with depth-first augmenting, and with every subset as a cut" {
    const n = 7;
    var rng = std.Random.DefaultPrng.init(2024);
    const r = rng.random();
    const df = @import("flow.zig");

    for (0..400) |_| {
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
        var searches: u32 = 0;
        const karp = maxFlow(net, 0, n - 1, &room.came, &room.queue, &searches);

        // The same graph again, solved depth-first.
        var other = Room(n, n * n){};
        var net2 = other.net();
        for (0..n) |a| for (0..n) |b| {
            if (cap[a][b] > 0) net2.add(@intCast(a), @intCast(b), cap[a][b]);
        };
        const depth = df.maxFlow(net2, 0, n - 1, &other.seen);
        try testing.expectEqual(depth, karp);

        // And the smallest split, by brute force.
        var best: i64 = std.math.maxInt(i64);
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << n)) : (mask += 1) {
            if (mask & 1 == 0) continue;
            if (mask & (@as(u32, 1) << (n - 1)) != 0) continue;
            var total: i64 = 0;
            for (0..n) |a| for (0..n) |b| {
                const a_near = mask & (@as(u32, 1) << @intCast(a)) != 0;
                const b_near = mask & (@as(u32, 1) << @intCast(b)) != 0;
                if (a_near and !b_near) total += cap[a][b];
            };
            best = @min(best, total);
        }
        try testing.expectEqual(best, karp);
    }
}
// #endregion cross
