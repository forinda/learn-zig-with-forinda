//! A range query for any operation that associates, not only addition.
//!
//! A Fenwick tree answers sums because a sum can be *subtracted*: the total of a range is one prefix minus another.
//! A minimum cannot. Knowing the smallest value in the first 90 items and the smallest in the first 10 tells you
//! nothing about the smallest in items 10 to 90.
//!
//! A segment tree keeps the answer for each block rather than each prefix, so a range is assembled from blocks
//! instead of being recovered by cancellation. It costs about twice the memory and a little more time, and it
//! works for anything that associates: minimum, maximum, greatest common divisor, matrix products.

const std = @import("std");

/// A segment tree over `T`, combining with `combine`, where `identity` is the value that changes nothing.
///
/// The layout is flat and bottom-up: leaf `i` lives at `nodes[count + i]`, and every internal node at `j` is the
/// combination of `nodes[2j]` and `nodes[2j + 1]`.
///
/// `count` need not be a power of two, and the order of the leaves is kept whatever it is, so the tree serves
/// operations that care about that order - matrix products, concatenation - as well as the ones that do not.
/// Keeping it is the reason `query` carries two running answers instead of one; the note there says why.
pub fn SegmentTree(comptime T: type, comptime combine: fn (T, T) T, comptime identity: T) type {
    return struct {
        const Self = @This();

        /// `2 * count` entries: the leaves in the upper half, the internal nodes below.
        nodes: []T,
        count: usize,

        pub fn init(nodes: []T, xs: []const T) Self {
            std.debug.assert(nodes.len >= xs.len * 2);
            const self: Self = .{ .nodes = nodes[0 .. xs.len * 2], .count = xs.len };
            for (xs, 0..) |x, i| self.nodes[self.count + i] = x;
            var j = self.count;
            while (j > 1) {
                j -= 1;
                self.nodes[j] = combine(self.nodes[2 * j], self.nodes[2 * j + 1]);
            }
            return self;
        }

        // #region update
        /// Set the value at `index`, then mend every node above it.
        pub fn set(self: Self, index: usize, value: T) void {
            var i = index + self.count;
            self.nodes[i] = value;
            while (i > 1) {
                i /= 2;
                self.nodes[i] = combine(self.nodes[2 * i], self.nodes[2 * i + 1]);
            }
        }
        // #endregion update

        // #region query
        /// Combine everything in `[lo, hi)`.
        ///
        /// Walk inwards from both ends at the bottom of the tree. Whenever one end sits on an odd node, that node
        /// is the start or end of a block that is not fully inside the range above, so take it now and step past
        /// it. Then halve both ends and repeat on the level above.
        ///
        /// The two ends keep separate running answers. The walk meets blocks out of order - the right end's blocks
        /// come up before some of the left end's - so a single accumulator would combine them in the order they
        /// were met rather than the order they lie in. Over four leaves `a b c d`, that returns `cab` for
        /// `[0, 3)`. Appending on the left and prepending on the right keeps each side in its own order, and
        /// joining them at the end puts the two sides the right way round.
        pub fn query(self: Self, lo: usize, hi: usize) T {
            std.debug.assert(lo <= hi and hi <= self.count);
            var left: T = identity;
            var right: T = identity;
            var l = lo + self.count;
            var h = hi + self.count;
            while (l < h) {
                if (l % 2 == 1) {
                    left = combine(left, self.nodes[l]);
                    l += 1;
                }
                if (h % 2 == 1) {
                    h -= 1;
                    right = combine(self.nodes[h], right);
                }
                l /= 2;
                h /= 2;
            }
            return combine(left, right);
        }
        // #endregion query
    };
}

fn addI64(a: i64, b: i64) i64 {
    return a +% b;
}
fn minI64(a: i64, b: i64) i64 {
    return @min(a, b);
}

pub const SumTree = SegmentTree(i64, addI64, 0);
pub const MinTree = SegmentTree(i64, minI64, std.math.maxInt(i64));

const testing = std.testing;

fn bruteSum(xs: []const i64, lo: usize, hi: usize) i64 {
    var total: i64 = 0;
    for (xs[lo..hi]) |x| total +%= x;
    return total;
}

fn bruteMin(xs: []const i64, lo: usize, hi: usize) i64 {
    var best: i64 = std.math.maxInt(i64);
    for (xs[lo..hi]) |x| best = @min(best, x);
    return best;
}

test "a worked example, both operations" {
    const xs = [_]i64{ 3, 1, 4, 1, 5 };
    var sum_nodes: [10]i64 = undefined;
    var min_nodes: [10]i64 = undefined;
    const sum = SumTree.init(&sum_nodes, &xs);
    const min = MinTree.init(&min_nodes, &xs);

    try testing.expectEqual(@as(i64, 14), sum.query(0, 5));
    try testing.expectEqual(@as(i64, 5), sum.query(1, 3)); // 1 + 4
    try testing.expectEqual(@as(i64, 1), min.query(0, 5));
    try testing.expectEqual(@as(i64, 1), min.query(1, 3));
    try testing.expectEqual(@as(i64, 4), min.query(2, 3)); // one item
}

test "an empty range gives the identity, for both" {
    const xs = [_]i64{ 3, 1, 4 };
    var sum_nodes: [6]i64 = undefined;
    var min_nodes: [6]i64 = undefined;
    try testing.expectEqual(@as(i64, 0), SumTree.init(&sum_nodes, &xs).query(1, 1));
    try testing.expectEqual(std.math.maxInt(i64), MinTree.init(&min_nodes, &xs).query(1, 1));
}

// #region cross
test "every range of every size agrees with the obvious answer, through updates" {
    // Sizes that are not powers of two included on purpose: that is where the layout is rotated.
    inline for ([_]usize{ 1, 2, 3, 5, 8, 13, 16, 17 }) |n| {
        var xs: [n]i64 = undefined;
        var sum_nodes: [n * 2]i64 = undefined;
        var min_nodes: [n * 2]i64 = undefined;
        var rng = std.Random.DefaultPrng.init(n);
        const r = rng.random();
        for (&xs) |*x| x.* = r.intRangeAtMost(i64, -50, 50);

        const sum = SumTree.init(&sum_nodes, &xs);
        const min = MinTree.init(&min_nodes, &xs);
        for (0..60) |_| {
            const at = r.uintLessThan(usize, n);
            const value = r.intRangeAtMost(i64, -50, 50);
            xs[at] = value;
            sum.set(at, value);
            min.set(at, value);
            for (0..n + 1) |lo| for (lo..n + 1) |hi| {
                try testing.expectEqual(bruteSum(&xs, lo, hi), sum.query(lo, hi));
                try testing.expectEqual(bruteMin(&xs, lo, hi), min.query(lo, hi));
            };
        }
    }
}
// #endregion cross

// #region order
/// Packs one 4-bit "letter" per slot, so concatenation can be checked with plain integers: an operation that
/// associates but very much cares about the order of its arguments. A u64 holds sixteen, which is the ceiling on
/// the counts these tests use.
fn joined(a: u64, b: u64) u64 {
    if (a == 0) return b;
    if (b == 0) return a;
    var shift: u6 = 0;
    var rest = b;
    while (rest != 0) : (rest >>= 4) shift += 4;
    return (a << shift) | b;
}

test "at a power-of-two count the leaves come back in order, partial ranges included" {
    // The full range is the case that hides an order bug, because both ends finish at the root together. The
    // partial ranges are where a single accumulator returns the blocks in the order it met them: 0x312 for [0, 3).
    const Joined = SegmentTree(u64, joined, 0);
    var nodes: [8]u64 = undefined;
    const t = Joined.init(&nodes, &[_]u64{ 1, 2, 3, 4 });

    try testing.expectEqual(@as(u64, 0x1234), t.query(0, 4));
    try testing.expectEqual(@as(u64, 0x123), t.query(0, 3));
    try testing.expectEqual(@as(u64, 0x234), t.query(1, 4));
    try testing.expectEqual(@as(u64, 0x23), t.query(1, 3));
    try testing.expectEqual(@as(u64, 0x3), t.query(2, 3));
}

test "the order holds at counts that are not powers of two, for every range" {
    // The leaves sit in a rotated order at these counts, which is what makes this worth checking rather than
    // assuming: the walk meets the rotated blocks in an order that still comes out right.
    inline for ([_]usize{ 3, 5, 6, 7, 9, 13 }) |n| {
        var nodes: [n * 2]u64 = undefined;
        var xs: [n]u64 = undefined;
        for (&xs, 0..) |*x, i| x.* = @intCast(i + 1);
        const t = SegmentTree(u64, joined, 0).init(&nodes, &xs);

        for (0..n) |lo| for (lo + 1..n + 1) |hi| {
            var want: u64 = 0;
            for (xs[lo..hi]) |v| want = joined(want, v);
            try testing.expectEqual(want, t.query(lo, hi));
        };
    }
}
// #endregion order

test "a minimum cannot be recovered by subtracting prefixes, which is why this exists" {
    // The smallest of the first 4 and the smallest of the first 2 say nothing about items 2 and 3.
    const xs = [_]i64{ 1, 9, 7, 8 };
    var nodes: [8]i64 = undefined;
    const min = MinTree.init(&nodes, &xs);
    try testing.expectEqual(@as(i64, 1), min.query(0, 4));
    try testing.expectEqual(@as(i64, 1), min.query(0, 2));
    try testing.expectEqual(@as(i64, 7), min.query(2, 4)); // not derivable from the two above
}
