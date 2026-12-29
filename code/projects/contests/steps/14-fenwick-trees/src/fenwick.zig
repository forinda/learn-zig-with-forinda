//! Range sums that survive updates, in a single array and about twenty lines.
//!
//! A prefix table answers a query in two reads and costs a full rebuild per update. A Fenwick tree - a binary
//! indexed tree - gives up the two reads for about log2(n) of them, and gets updates at the same price. When
//! updates are anything but rare, that trade is overwhelming.
//!
//! The idea: slot `i` holds the total of a block of values ending at `i`, and the block's length is the lowest set
//! bit of `i`. So slot 8 (binary 1000) covers eight values, slot 12 (1100) covers four, and slot 7 (0111) covers
//! one. Any prefix is a handful of these blocks, found by clearing one bit at a time.

const std = @import("std");

pub const Fenwick = struct {
    /// One longer than the array it covers: index 0 is unused, because the bit trick needs a nonzero index.
    tree: []i64,

    pub fn init(tree: []i64) Fenwick {
        @memset(tree, 0);
        return .{ .tree = tree };
    }

    /// How many values this covers.
    pub fn len(self: Fenwick) usize {
        return self.tree.len - 1;
    }

    // #region lowbit
    /// The lowest set bit of `i`, which is the length of the block slot `i` is responsible for.
    ///
    /// In two's complement, negating flips every bit and adds one, so `i` and `-i` agree on exactly one bit: the
    /// lowest that was set. `0 -% i` is that negation, written so it does not trap on unsigned values.
    fn lowBit(i: usize) usize {
        return i & (0 -% i);
    }
    // #endregion lowbit

    // #region add
    /// Add `delta` to the value at `index`, counting from 0.
    ///
    /// Every slot whose block covers this index must learn about it. Adding the low bit walks exactly those slots,
    /// each step jumping to the next larger block containing the last - so the walk is one slot per set bit.
    pub fn add(self: Fenwick, index: usize, delta: i64) void {
        var i = index + 1; // the tree is 1-based
        while (i <= self.len()) : (i += lowBit(i)) self.tree[i] +%= delta;
    }
    // #endregion add

    // #region prefix
    /// The total of the first `count` values.
    ///
    /// Clearing the low bit each time walks down through the blocks that tile the prefix exactly once each.
    pub fn prefixSum(self: Fenwick, count: usize) i64 {
        std.debug.assert(count <= self.len());
        var total: i64 = 0;
        var i = count;
        while (i > 0) : (i -= lowBit(i)) total +%= self.tree[i];
        return total;
    }
    // #endregion prefix

    /// The total of `xs[lo..hi]`.
    pub fn rangeSum(self: Fenwick, lo: usize, hi: usize) i64 {
        std.debug.assert(lo <= hi);
        return self.prefixSum(hi) -% self.prefixSum(lo);
    }

    /// Fill from an array. O(n) rather than n calls to `add`, by letting each slot pass its total to its parent.
    pub fn fill(self: Fenwick, xs: []const i64) void {
        std.debug.assert(xs.len == self.len());
        for (xs, 0..) |x, i| self.tree[i + 1] = x;
        for (1..self.len() + 1) |i| {
            const parent = i + lowBit(i);
            if (parent <= self.len()) self.tree[parent] +%= self.tree[i];
        }
    }
};

const testing = std.testing;

/// The obvious answer, for the tests to check against.
fn bruteSum(xs: []const i64, lo: usize, hi: usize) i64 {
    var total: i64 = 0;
    for (xs[lo..hi]) |x| total +%= x;
    return total;
}

test "the low bit is the block length, on the values the walk actually visits" {
    try testing.expectEqual(@as(usize, 1), Fenwick.lowBit(1));
    try testing.expectEqual(@as(usize, 2), Fenwick.lowBit(2));
    try testing.expectEqual(@as(usize, 1), Fenwick.lowBit(3));
    try testing.expectEqual(@as(usize, 4), Fenwick.lowBit(4));
    try testing.expectEqual(@as(usize, 1), Fenwick.lowBit(7));
    try testing.expectEqual(@as(usize, 8), Fenwick.lowBit(8));
    try testing.expectEqual(@as(usize, 4), Fenwick.lowBit(12));
}

test "a worked example, built one value at a time" {
    var buf: [6]i64 = undefined;
    const f = Fenwick.init(&buf);
    const xs = [_]i64{ 3, 1, 4, 1, 5 };
    for (xs, 0..) |x, i| f.add(i, x);

    try testing.expectEqual(@as(i64, 0), f.prefixSum(0));
    try testing.expectEqual(@as(i64, 3), f.prefixSum(1));
    try testing.expectEqual(@as(i64, 14), f.prefixSum(5));
    try testing.expectEqual(@as(i64, 5), f.rangeSum(1, 3)); // 1 + 4
    try testing.expectEqual(@as(i64, 0), f.rangeSum(2, 2));
}

test "filling in one pass gives the same tree as adding one at a time" {
    const xs = [_]i64{ 3, 1, 4, 1, 5, 9, 2, 6, 5, 3 };
    var one_at_a_time: [xs.len + 1]i64 = undefined;
    var in_one_pass: [xs.len + 1]i64 = undefined;

    const a = Fenwick.init(&one_at_a_time);
    for (xs, 0..) |x, i| a.add(i, x);
    const b = Fenwick.init(&in_one_pass);
    b.fill(&xs);

    try testing.expectEqualSlices(i64, a.tree, b.tree);
}

test "every range matches the obvious answer, through a run of updates" {
    const n = 32;
    var xs: [n]i64 = undefined;
    var buf: [n + 1]i64 = undefined;
    var rng = std.Random.DefaultPrng.init(21);
    const r = rng.random();

    for (&xs) |*x| x.* = r.intRangeAtMost(i64, -50, 50);
    const f = Fenwick.init(&buf);
    f.fill(&xs);

    for (0..200) |_| {
        const at = r.uintLessThan(usize, n);
        const delta = r.intRangeAtMost(i64, -20, 20);
        xs[at] +%= delta;
        f.add(at, delta);
        for (0..n + 1) |lo| for (lo..n + 1) |hi| {
            try testing.expectEqual(bruteSum(&xs, lo, hi), f.rangeSum(lo, hi));
        };
    }
}

test "one value, and the empty tree" {
    var one: [2]i64 = undefined;
    const f = Fenwick.init(&one);
    f.add(0, 7);
    try testing.expectEqual(@as(i64, 7), f.prefixSum(1));
    try testing.expectEqual(@as(i64, 7), f.rangeSum(0, 1));

    var none: [1]i64 = undefined;
    const e = Fenwick.init(&none);
    try testing.expectEqual(@as(usize, 0), e.len());
    try testing.expectEqual(@as(i64, 0), e.prefixSum(0));
}

test "a walk never visits more slots than the index has bits" {
    // 2^20 values: a prefix query clears one bit at a time, so at most 20 slots however large the index.
    const n = 1 << 20;
    const tree = testing.allocator.alloc(i64, n + 1) catch unreachable;
    defer testing.allocator.free(tree);
    const f = Fenwick.init(tree);

    var visits: usize = 0;
    var i: usize = n - 1; // 0b11111111111111111111, every bit set: the worst index there is
    while (i > 0) : (i -= Fenwick.lowBit(i)) visits += 1;
    try testing.expectEqual(@as(usize, 20), visits);
    try testing.expectEqual(@as(i64, 0), f.prefixSum(n - 1));
}
