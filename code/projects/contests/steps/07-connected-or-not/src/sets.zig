//! Keeping track of which things belong to the same group, the simplest way that works.
//!
//! The question is "are these two in the same group?", asked and answered while groups keep merging. Each group is
//! a tree, every member points at its parent, and the root stands for the group. Two things are in the same group
//! when walking up from each of them ends at the same root.
//!
//! This version does nothing clever on purpose. The next two steps fix what it gets wrong, and the point of the
//! numbers it prints is to show there is something to fix.

const std = @import("std");

/// A forest of groups over `0..parent.len`, each member pointing at its parent.
pub const Sets = struct {
    parent: []u32,

    /// Every item starts in a group of its own, so it is its own root.
    pub fn init(parent: []u32) Sets {
        for (parent, 0..) |*p, i| p.* = @intCast(i);
        return .{ .parent = parent };
    }

    // #region find
    /// The root of `x`'s group: walk up until an item is its own parent.
    pub fn find(self: Sets, x: u32) u32 {
        var at = x;
        while (self.parent[at] != at) at = self.parent[at];
        return at;
    }
    // #endregion find

    // #region join
    /// Merge the two groups. Hangs one root under the other, with nothing deciding which way round.
    pub fn join(self: Sets, a: u32, b: u32) void {
        const ra = self.find(a);
        const rb = self.find(b);
        if (ra == rb) return; // already together: joining them again must not make a loop
        self.parent[ra] = rb;
    }
    // #endregion join

    pub fn connected(self: Sets, a: u32, b: u32) bool {
        return self.find(a) == self.find(b);
    }

    /// How many steps `find(x)` takes. Not part of the structure - it is here to be measured.
    pub fn depth(self: Sets, x: u32) usize {
        var hops: usize = 0;
        var at = x;
        while (self.parent[at] != at) : (hops += 1) at = self.parent[at];
        return hops;
    }

    /// The deepest any item sits, which is the worst a single `find` can cost.
    pub fn deepest(self: Sets) usize {
        var worst: usize = 0;
        for (0..self.parent.len) |i| worst = @max(worst, self.depth(@intCast(i)));
        return worst;
    }

    /// How many separate groups there are.
    pub fn groups(self: Sets) usize {
        var n: usize = 0;
        for (self.parent, 0..) |p, i| {
            if (p == i) n += 1;
        }
        return n;
    }
};

const testing = std.testing;

test "everything starts alone" {
    var buf: [5]u32 = undefined;
    const s = Sets.init(&buf);
    try testing.expectEqual(@as(usize, 5), s.groups());
    for (0..5) |i| for (0..5) |j| {
        try testing.expectEqual(i == j, s.connected(@intCast(i), @intCast(j)));
    };
}

test "joining two makes them connected, and leaves the rest alone" {
    var buf: [5]u32 = undefined;
    const s = Sets.init(&buf);
    s.join(1, 3);
    try testing.expect(s.connected(1, 3));
    try testing.expect(s.connected(3, 1)); // the question is symmetric
    try testing.expect(!s.connected(1, 2));
    try testing.expectEqual(@as(usize, 4), s.groups());
}

test "connection carries: joining a to b and b to c puts a with c" {
    var buf: [4]u32 = undefined;
    const s = Sets.init(&buf);
    s.join(0, 1);
    s.join(1, 2);
    try testing.expect(s.connected(0, 2));
    try testing.expectEqual(@as(usize, 2), s.groups()); // {0,1,2} and {3}
}

test "joining the same pair twice changes nothing, and never makes a loop" {
    var buf: [3]u32 = undefined;
    const s = Sets.init(&buf);
    s.join(0, 1);
    const before = s.groups();
    s.join(0, 1);
    s.join(1, 0);
    s.join(2, 2); // an item with itself
    try testing.expectEqual(before, s.groups());
    // Without the ra == rb guard, join(1, 0) would point a root at itself's descendant and find would never stop.
    try testing.expectEqual(s.find(0), s.find(1));
}

test "the whole set can be merged into one group" {
    var buf: [16]u32 = undefined;
    const s = Sets.init(&buf);
    for (1..16) |i| s.join(0, @intCast(i));
    try testing.expectEqual(@as(usize, 1), s.groups());
    for (0..16) |i| try testing.expect(s.connected(0, @intCast(i)));
}

test "joined in a chain, the structure degenerates into a chain" {
    // This is the failure the next step fixes: 64 items joined in order leave one item 63 hops from its root.
    var buf: [64]u32 = undefined;
    const s = Sets.init(&buf);
    for (0..63) |i| s.join(@intCast(i), @intCast(i + 1));
    try testing.expectEqual(@as(usize, 1), s.groups());
    try testing.expectEqual(@as(usize, 63), s.deepest());
}
