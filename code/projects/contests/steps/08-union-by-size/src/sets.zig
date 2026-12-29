//! Disjoint sets, with one rule added: the smaller group is hung under the larger.
//!
//! The previous step's structure answers every question correctly and can still cost a full walk of the input,
//! because nothing decides which root goes under which. This decides, and the decision is enough on its own to
//! bound every walk by log2(n) - no path rewriting needed yet.

const std = @import("std");

/// A forest of groups, each root knowing how many items its group holds.
pub const Sets = struct {
    parent: []u32,
    /// Meaningful only at a root. Kept for every item so there is no second array to keep in step.
    size: []u32,

    pub fn init(parent: []u32, size: []u32) Sets {
        std.debug.assert(parent.len == size.len);
        for (parent, size, 0..) |*p, *n, i| {
            p.* = @intCast(i);
            n.* = 1;
        }
        return .{ .parent = parent, .size = size };
    }

    pub fn find(self: Sets, x: u32) u32 {
        var at = x;
        while (self.parent[at] != at) at = self.parent[at];
        return at;
    }

    // #region join
    /// Merge the two groups, hanging the smaller one under the larger.
    ///
    /// This is the whole of the improvement. An item only gets deeper when its own group is the smaller one, and
    /// then the group it lands in is at least twice the size it was. A group can double at most log2(n) times
    /// before it holds everything, so nothing ever ends up more than log2(n) hops from its root.
    pub fn join(self: Sets, a: u32, b: u32) void {
        var ra = self.find(a);
        var rb = self.find(b);
        if (ra == rb) return;
        if (self.size[ra] > self.size[rb]) std.mem.swap(u32, &ra, &rb); // rb is now the larger
        self.parent[ra] = rb;
        self.size[rb] += self.size[ra];
    }
    // #endregion join

    pub fn connected(self: Sets, a: u32, b: u32) bool {
        return self.find(a) == self.find(b);
    }

    /// How many items are in `x`'s group.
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

/// Somewhere for the tests to build a small forest.
fn scratch(comptime n: usize, parent: *[n]u32, size: *[n]u32) Sets {
    return Sets.init(parent, size);
}

test "the answers are the same as the simple version's" {
    var p: [5]u32 = undefined;
    var z: [5]u32 = undefined;
    const s = scratch(5, &p, &z);
    try testing.expectEqual(@as(usize, 5), s.groups());
    s.join(1, 3);
    try testing.expect(s.connected(1, 3));
    try testing.expect(!s.connected(1, 2));
    s.join(3, 2);
    try testing.expect(s.connected(1, 2)); // carried through 3
    try testing.expectEqual(@as(usize, 3), s.groupSize(1));
}

test "group sizes add up, and every item reports its group's size" {
    var p: [8]u32 = undefined;
    var z: [8]u32 = undefined;
    const s = scratch(8, &p, &z);
    s.join(0, 1);
    s.join(2, 3);
    s.join(0, 2);
    for ([_]u32{ 0, 1, 2, 3 }) |x| try testing.expectEqual(@as(u32, 4), s.groupSize(x));
    for ([_]u32{ 4, 5, 6, 7 }) |x| try testing.expectEqual(@as(u32, 1), s.groupSize(x));
}

test "the sizes always total the number of items" {
    var p: [32]u32 = undefined;
    var z: [32]u32 = undefined;
    const s = scratch(32, &p, &z);
    var rng = std.Random.DefaultPrng.init(5);
    const r = rng.random();
    for (0..100) |_| {
        s.join(r.intRangeLessThan(u32, 0, 32), r.intRangeLessThan(u32, 0, 32));
        var total: u32 = 0;
        for (0..32) |i| {
            if (p[i] == i) total += z[i]; // only roots count
        }
        try testing.expectEqual(@as(u32, 32), total);
    }
}

// #region bound
test "joined in a chain, nothing is more than log2(n) hops deep" {
    // The same join order that left the previous step's item 0 at 63 hops.
    var p: [64]u32 = undefined;
    var z: [64]u32 = undefined;
    const s = scratch(64, &p, &z);
    for (0..63) |i| s.join(@intCast(i), @intCast(i + 1));
    try testing.expectEqual(@as(usize, 1), s.groups());
    try testing.expect(s.deepest() <= 6); // log2(64)
}

test "no join order can push anything past log2(n)" {
    // Random orders, repeatedly: the bound is a property of the rule, not of the order joins arrive in.
    var p: [256]u32 = undefined;
    var z: [256]u32 = undefined;
    var rng = std.Random.DefaultPrng.init(17);
    const r = rng.random();
    for (0..200) |_| {
        const s = scratch(256, &p, &z);
        for (0..255) |_| s.join(r.intRangeLessThan(u32, 0, 256), r.intRangeLessThan(u32, 0, 256));
        try testing.expect(s.deepest() <= 8); // log2(256)
    }
}
// #endregion bound
