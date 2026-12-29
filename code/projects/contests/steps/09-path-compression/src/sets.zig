//! Disjoint sets with both improvements: the smaller group goes under the larger, and every walk flattens the path
//! it took on the way back.
//!
//! Union by size bounds a walk by log2(n). Path compression makes the walk pay for itself: having found the root
//! the expensive way once, every item passed on the way is pointed straight at it, so nobody walks that path again.

const std = @import("std");

pub const Sets = struct {
    parent: []u32,
    size: []u32,

    pub fn init(parent: []u32, size: []u32) Sets {
        std.debug.assert(parent.len == size.len);
        for (parent, size, 0..) |*p, *n, i| {
            p.* = @intCast(i);
            n.* = 1;
        }
        return .{ .parent = parent, .size = size };
    }

    // #region find
    /// The root of `x`'s group, pointing everything on the way there straight at it.
    ///
    /// Two passes: the first finds the root, the second rewrites the path. Doing it in one pass needs recursion or
    /// a stack; this needs neither, and a contest solution with a million items has reason to avoid both.
    pub fn find(self: Sets, x: u32) u32 {
        var root = x;
        while (self.parent[root] != root) root = self.parent[root];

        var at = x;
        while (self.parent[at] != root) {
            const next = self.parent[at];
            self.parent[at] = root;
            at = next;
        }
        return root;
    }
    // #endregion find

    /// The root, and how many hops the walk took before any rewriting. For measuring, not for solutions.
    pub fn findCounting(self: Sets, x: u32, hops: *usize) u32 {
        var at = x;
        while (self.parent[at] != at) : (hops.* += 1) at = self.parent[at];
        return self.find(x);
    }

    pub fn join(self: Sets, a: u32, b: u32) void {
        var ra = self.find(a);
        var rb = self.find(b);
        if (ra == rb) return;
        if (self.size[ra] > self.size[rb]) std.mem.swap(u32, &ra, &rb);
        self.parent[ra] = rb;
        self.size[rb] += self.size[ra];
    }

    pub fn connected(self: Sets, a: u32, b: u32) bool {
        return self.find(a) == self.find(b);
    }

    pub fn groupSize(self: Sets, x: u32) u32 {
        return self.size[self.find(x)];
    }

    pub fn depth(self: Sets, x: u32) usize {
        var hops: usize = 0;
        var at = x;
        while (self.parent[at] != at) : (hops += 1) at = self.parent[at];
        return hops;
    }

    pub fn deepest(self: Sets) usize {
        var worst: usize = 0;
        for (0..self.parent.len) |i| worst = @max(worst, self.depth(@intCast(i)));
        return worst;
    }

    pub fn groups(self: Sets) usize {
        var n: usize = 0;
        for (self.parent, 0..) |p, i| {
            if (p == i) n += 1;
        }
        return n;
    }
};

const testing = std.testing;

test "compression does not change any answer" {
    var p: [8]u32 = undefined;
    var z: [8]u32 = undefined;
    const s = Sets.init(&p, &z);
    s.join(0, 1);
    s.join(2, 3);
    s.join(0, 2);
    try testing.expect(s.connected(1, 3));
    try testing.expect(!s.connected(1, 4));
    try testing.expectEqual(@as(u32, 4), s.groupSize(0));
    try testing.expectEqual(@as(usize, 5), s.groups()); // {0,1,2,3}, 4, 5, 6, 7
}

// #region flatten
test "one find flattens the path it walked" {
    // Build a deliberate chain by writing the parents directly, so there is something to flatten.
    var p = [_]u32{ 1, 2, 3, 4, 4 };
    var z = [_]u32{ 1, 1, 1, 1, 5 };
    const s: Sets = .{ .parent = &p, .size = &z };
    try testing.expectEqual(@as(usize, 4), s.depth(0));

    try testing.expectEqual(@as(u32, 4), s.find(0));
    // Everything the walk passed now points at the root, not only the item asked about.
    for ([_]u32{ 0, 1, 2, 3 }) |x| try testing.expectEqual(@as(usize, 1), s.depth(x));
}

test "the second find on the same path is as short as it can be" {
    var p = [_]u32{ 1, 2, 3, 4, 4 };
    var z = [_]u32{ 1, 1, 1, 1, 5 };
    const s: Sets = .{ .parent = &p, .size = &z };

    var first: usize = 0;
    _ = s.findCounting(0, &first);
    var second: usize = 0;
    _ = s.findCounting(0, &second);
    try testing.expectEqual(@as(usize, 4), first);
    try testing.expectEqual(@as(usize, 1), second);
}
// #endregion flatten

test "a root finds itself in no hops, and stays its own parent" {
    var p: [3]u32 = undefined;
    var z: [3]u32 = undefined;
    const s = Sets.init(&p, &z);
    var hops: usize = 0;
    try testing.expectEqual(@as(u32, 2), s.findCounting(2, &hops));
    try testing.expectEqual(@as(usize, 0), hops);
    try testing.expectEqual(@as(u32, 2), p[2]);
}

test "random joins and queries agree with a plain reachability check" {
    // The answers are checked against something with no cleverness in it at all: walk the recorded pairs.
    const n = 40;
    var p: [n]u32 = undefined;
    var z: [n]u32 = undefined;
    const s = Sets.init(&p, &z);
    var edges: [60][2]u32 = undefined;
    var edge_count: usize = 0;

    var rng = std.Random.DefaultPrng.init(31);
    const r = rng.random();
    for (0..60) |_| {
        const a = r.intRangeLessThan(u32, 0, n);
        const b = r.intRangeLessThan(u32, 0, n);
        s.join(a, b);
        edges[edge_count] = .{ a, b };
        edge_count += 1;

        for (0..n) |x| for (0..n) |y| {
            const want = reachable(edges[0..edge_count], @intCast(x), @intCast(y), n);
            try testing.expectEqual(want, s.connected(@intCast(x), @intCast(y)));
        };
    }
}

/// Is `b` reachable from `a` through the recorded pairs? Repeated sweeps until nothing changes: slow and obvious.
fn reachable(edges: []const [2]u32, a: u32, b: u32, comptime n: usize) bool {
    var seen: [n]bool = @splat(false);
    seen[a] = true;
    var changed = true;
    while (changed) {
        changed = false;
        for (edges) |e| {
            if (seen[e[0]] and !seen[e[1]]) {
                seen[e[1]] = true;
                changed = true;
            }
            if (seen[e[1]] and !seen[e[0]]) {
                seen[e[0]] = true;
                changed = true;
            }
        }
    }
    return seen[b];
}
