//! How much can get through a network, and the one idea the whole stage rests on.
//!
//! A pipe network with capacities on the edges. Push as much as possible from a source to a sink, with nothing
//! created or destroyed at any node in between.
//!
//! The obvious plan is to find a route with spare capacity, push as much as it allows, and repeat. That plan is
//! wrong on its own, because an early choice can block a better one and there is no way to take it back.
//!
//! The repair is the whole subject. Alongside every edge, keep a **residual** edge pointing the other way,
//! carrying however much has already been pushed. Sending flow backwards along it means cancelling flow that
//! was sent forwards - undoing an earlier decision without ever having to recognise it as a mistake. With that,
//! "find a route with spare capacity and push" is not a heuristic any more. It is an algorithm that finishes
//! with the true maximum.

const std = @import("std");

// #region network
/// Edges are stored in pairs: `i` and `i ^ 1` are each other's residual, so one xor finds the partner.
pub const Network = struct {
    /// `to[i]` is where edge `i` points; `capacity[i]` is what is still free on it.
    to: []u32,
    capacity: []i64,
    /// A linked list of edges per node: `head[v]` is v's first edge, `next[i]` the one after `i`.
    head: []i32,
    next: []i32,
    len: usize,

    pub fn init(to: []u32, capacity: []i64, head: []i32, next: []i32) Network {
        @memset(head, -1);
        return .{ .to = to, .capacity = capacity, .head = head, .next = next, .len = 0 };
    }

    pub fn count(self: Network) usize {
        return self.head.len;
    }

    /// Add a directed edge of capacity `cap`, and its residual of capacity 0 pointing back.
    pub fn add(self: *Network, from: u32, to: u32, cap: i64) void {
        std.debug.assert(cap >= 0);
        self.to[self.len] = to;
        self.capacity[self.len] = cap;
        self.next[self.len] = self.head[from];
        self.head[from] = @intCast(self.len);
        self.len += 1;

        self.to[self.len] = from;
        self.capacity[self.len] = 0; // nothing has been pushed yet, so nothing can be taken back
        self.next[self.len] = self.head[to];
        self.head[to] = @intCast(self.len);
        self.len += 1;
    }

    /// Push `amount` along edge `i`, taking it off `i` and giving it to the residual.
    pub fn push(self: Network, i: usize, amount: i64) void {
        self.capacity[i] -= amount;
        self.capacity[i ^ 1] += amount;
    }
};
// #endregion network

// #region augment
/// One depth-first search for a route with spare capacity, pushing as much as that route allows.
///
/// Returns what it pushed, or 0 when no route is left - which is the signal that the flow is maximum.
pub fn augment(net: Network, at: u32, sink: u32, limit: i64, seen: []bool) i64 {
    if (at == sink) return limit;
    seen[at] = true;

    var i = net.head[at];
    while (i >= 0) : (i = net.next[@intCast(i)]) {
        const e: usize = @intCast(i);
        const w = net.to[e];
        if (seen[w] or net.capacity[e] <= 0) continue;

        const pushed = augment(net, w, sink, @min(limit, net.capacity[e]), seen);
        if (pushed > 0) {
            net.push(e, pushed);
            return pushed;
        }
    }
    return 0;
}

/// Augment until no route is left. `seen` is cleared before each search.
pub fn maxFlow(net: Network, source: u32, sink: u32, seen: []bool) i64 {
    var total: i64 = 0;
    while (true) {
        @memset(seen, false);
        const pushed = augment(net, source, sink, std.math.maxInt(i64), seen);
        if (pushed == 0) return total;
        total += pushed;
    }
}
// #endregion augment

const testing = std.testing;

/// Room for a network of `n` nodes and `m` directed edges.
fn Room(comptime n: usize, comptime m: usize) type {
    return struct {
        to: [m * 2]u32 = undefined,
        capacity: [m * 2]i64 = undefined,
        head: [n]i32 = undefined,
        next: [m * 2]i32 = undefined,
        seen: [n]bool = undefined,

        fn net(self: *@This()) Network {
            return Network.init(&self.to, &self.capacity, &self.head, &self.next);
        }
    };
}

test "a worked example: two pipes into one bottleneck" {
    // 0 -> 1 (3), 0 -> 2 (2), 1 -> 3 (2), 2 -> 3 (3). The sink can take 5 but each route is capped.
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 3);
    net.add(0, 2, 2);
    net.add(1, 3, 2);
    net.add(2, 3, 3);
    try testing.expectEqual(@as(i64, 4), maxFlow(net, 0, 3, &room.seen));
}

// #region cancel
test "the residual edge lets a first choice be taken back" {
    // The classic shape. Without residuals, sending 1 through the middle edge 1->2 blocks the answer at 1.
    // With them, the second route can cancel the middle and the answer is 2.
    var room = Room(4, 5){};
    var net = room.net();
    net.add(0, 1, 1);
    net.add(0, 2, 1);
    net.add(1, 2, 1); // the middle edge, the one an early choice wastes
    net.add(1, 3, 1);
    net.add(2, 3, 1);
    try testing.expectEqual(@as(i64, 2), maxFlow(net, 0, 3, &room.seen));
}
// #endregion cancel

test "no route at all is a flow of zero" {
    var room = Room(3, 1){};
    var net = room.net();
    net.add(0, 1, 5);
    try testing.expectEqual(@as(i64, 0), maxFlow(net, 0, 2, &room.seen));
}

test "flow is conserved at every node in between" {
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 3);
    net.add(0, 2, 2);
    net.add(1, 3, 2);
    net.add(2, 3, 3);
    const total = maxFlow(net, 0, 3, &room.seen);

    // What flowed along a forward edge is what its residual now carries.
    for (1..net.count() - 1) |v| {
        var in: i64 = 0;
        var out: i64 = 0;
        var i = net.head[v];
        while (i >= 0) : (i = net.next[@intCast(i)]) {
            const e: usize = @intCast(i);
            if (e % 2 == 0) out += net.capacity[e ^ 1] else in += net.capacity[e];
        }
        try testing.expectEqual(in, out);
    }
    try testing.expectEqual(@as(i64, 4), total);
}

// #region cross
test "random small networks agree with trying every subset as a cut" {
    // Max flow equals min cut, which the next pages prove. Here it is only used as an independent answer:
    // the smallest total capacity crossing any split that separates source from sink.
    const n = 7;
    var rng = std.Random.DefaultPrng.init(55);
    const r = rng.random();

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
        const flow = maxFlow(net, 0, n - 1, &room.seen);

        // Every split with 0 on one side and n-1 on the other.
        var best: i64 = std.math.maxInt(i64);
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << n)) : (mask += 1) {
            if (mask & 1 == 0) continue; // source must be on the near side
            if (mask & (@as(u32, 1) << (n - 1)) != 0) continue; // sink must not be
            var total: i64 = 0;
            for (0..n) |a| for (0..n) |b| {
                const a_near = mask & (@as(u32, 1) << @intCast(a)) != 0;
                const b_near = mask & (@as(u32, 1) << @intCast(b)) != 0;
                if (a_near and !b_near) total += cap[a][b];
            };
            best = @min(best, total);
        }
        try testing.expectEqual(best, flow);
    }
}
// #endregion cross
