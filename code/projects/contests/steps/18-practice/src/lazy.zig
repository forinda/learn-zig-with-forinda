//! Updating a whole range as cheaply as reading one.
//!
//! A segment tree changes one value in log n. Adding 1 to every value in a range of 500,000 means 500,000 of those,
//! which is worse than just walking the array.
//!
//! The way out is to not do the work. When an update covers a node's whole range, record the pending change at
//! that node and stop. The node's own total can be corrected arithmetically - adding `d` to each of `k` values adds
//! `d * k` to their sum - so the answer stays right while the children stay stale. Anything that later needs to
//! look below the node pushes the pending change down one level first, on the way past.

const std = @import("std");

/// Range add, range sum.
pub const LazySum = struct {
    /// Node totals and pending additions, both indexed 1..4n: a recursive layout needs the room.
    sums: []i64,
    pending: []i64,
    count: usize,

    pub fn init(sums: []i64, pending: []i64, xs: []const i64) LazySum {
        std.debug.assert(sums.len >= xs.len * 4 and pending.len >= xs.len * 4);
        @memset(sums[0 .. xs.len * 4], 0);
        @memset(pending[0 .. xs.len * 4], 0);
        const self: LazySum = .{ .sums = sums, .pending = pending, .count = xs.len };
        if (xs.len > 0) self.buildNode(1, 0, xs.len - 1, xs);
        return self;
    }

    fn buildNode(self: LazySum, node: usize, lo: usize, hi: usize, xs: []const i64) void {
        if (lo == hi) {
            self.sums[node] = xs[lo];
            return;
        }
        const mid = lo + (hi - lo) / 2;
        self.buildNode(node * 2, lo, mid, xs);
        self.buildNode(node * 2 + 1, mid + 1, hi, xs);
        self.sums[node] = self.sums[node * 2] +% self.sums[node * 2 + 1];
    }

    // #region apply
    /// Record that every value under `node` gained `delta`, without touching anything below it.
    ///
    /// The total can be fixed on the spot: `delta` added to each of `(hi - lo + 1)` values raises the total by
    /// their product. That is the whole reason this works for sums, and why a different operation needs a
    /// different version of this one line.
    fn apply(self: LazySum, node: usize, lo: usize, hi: usize, delta: i64) void {
        self.sums[node] +%= delta *% @as(i64, @intCast(hi - lo + 1));
        self.pending[node] +%= delta;
    }

    /// Move a pending change one level down, so the children can be looked at.
    fn push(self: LazySum, node: usize, lo: usize, hi: usize) void {
        const delta = self.pending[node];
        if (delta == 0 or lo == hi) return;
        const mid = lo + (hi - lo) / 2;
        self.apply(node * 2, lo, mid, delta);
        self.apply(node * 2 + 1, mid + 1, hi, delta);
        self.pending[node] = 0;
    }
    // #endregion apply

    // #region addRange
    /// Add `delta` to every value in `[from, to)`.
    pub fn addRange(self: LazySum, from: usize, to: usize, delta: i64) void {
        std.debug.assert(from <= to and to <= self.count);
        if (from == to or self.count == 0) return;
        self.addNode(1, 0, self.count - 1, from, to - 1, delta);
    }

    fn addNode(self: LazySum, node: usize, lo: usize, hi: usize, l: usize, r: usize, delta: i64) void {
        if (r < lo or hi < l) return; // nothing of this node is in the range
        if (l <= lo and hi <= r) return self.apply(node, lo, hi, delta); // all of it is: stop here
        self.push(node, lo, hi);
        const mid = lo + (hi - lo) / 2;
        self.addNode(node * 2, lo, mid, l, r, delta);
        self.addNode(node * 2 + 1, mid + 1, hi, l, r, delta);
        self.sums[node] = self.sums[node * 2] +% self.sums[node * 2 + 1];
    }
    // #endregion addRange

    /// The total of `[from, to)`.
    pub fn rangeSum(self: LazySum, from: usize, to: usize) i64 {
        std.debug.assert(from <= to and to <= self.count);
        if (from == to or self.count == 0) return 0;
        return self.sumNode(1, 0, self.count - 1, from, to - 1);
    }

    fn sumNode(self: LazySum, node: usize, lo: usize, hi: usize, l: usize, r: usize) i64 {
        if (r < lo or hi < l) return 0;
        if (l <= lo and hi <= r) return self.sums[node];
        self.push(node, lo, hi);
        const mid = lo + (hi - lo) / 2;
        return self.sumNode(node * 2, lo, mid, l, r) +% self.sumNode(node * 2 + 1, mid + 1, hi, l, r);
    }
};

const testing = std.testing;

test "a worked example" {
    const xs = [_]i64{ 1, 2, 3, 4, 5 };
    var sums: [20]i64 = undefined;
    var pending: [20]i64 = undefined;
    const t = LazySum.init(&sums, &pending, &xs);

    try testing.expectEqual(@as(i64, 15), t.rangeSum(0, 5));
    t.addRange(1, 4, 10); // 1, 12, 13, 14, 5
    try testing.expectEqual(@as(i64, 45), t.rangeSum(0, 5));
    try testing.expectEqual(@as(i64, 39), t.rangeSum(1, 4));
    try testing.expectEqual(@as(i64, 12), t.rangeSum(1, 2));
    try testing.expectEqual(@as(i64, 5), t.rangeSum(4, 5)); // untouched
}

test "an empty range changes nothing and totals nothing" {
    const xs = [_]i64{ 1, 2, 3 };
    var sums: [12]i64 = undefined;
    var pending: [12]i64 = undefined;
    const t = LazySum.init(&sums, &pending, &xs);
    t.addRange(1, 1, 99);
    try testing.expectEqual(@as(i64, 6), t.rangeSum(0, 3));
    try testing.expectEqual(@as(i64, 0), t.rangeSum(2, 2));
}

test "overlapping range updates accumulate" {
    const xs = [_]i64{ 0, 0, 0, 0 };
    var sums: [16]i64 = undefined;
    var pending: [16]i64 = undefined;
    const t = LazySum.init(&sums, &pending, &xs);
    t.addRange(0, 3, 1); // 1 1 1 0
    t.addRange(1, 4, 2); // 1 3 3 2
    try testing.expectEqual(@as(i64, 9), t.rangeSum(0, 4));
    try testing.expectEqual(@as(i64, 3), t.rangeSum(1, 2));
    try testing.expectEqual(@as(i64, 2), t.rangeSum(3, 4));
}

// #region cross
test "random range updates and queries agree with a plain array, at many sizes" {
    inline for ([_]usize{ 1, 2, 3, 7, 16, 23 }) |n| {
        var xs: [n]i64 = undefined;
        var sums: [n * 4]i64 = undefined;
        var pending: [n * 4]i64 = undefined;
        var rng = std.Random.DefaultPrng.init(n * 7 + 1);
        const r = rng.random();
        for (&xs) |*x| x.* = r.intRangeAtMost(i64, -20, 20);

        const t = LazySum.init(&sums, &pending, &xs);
        for (0..120) |_| {
            const a = r.uintAtMost(usize, n);
            const b = r.uintAtMost(usize, n);
            const from = @min(a, b);
            const to = @max(a, b);
            const delta = r.intRangeAtMost(i64, -10, 10);

            // The obvious version: just add it to every element.
            for (xs[from..to]) |*x| x.* +%= delta;
            t.addRange(from, to, delta);

            for (0..n + 1) |lo| for (lo..n + 1) |hi| {
                var want: i64 = 0;
                for (xs[lo..hi]) |x| want +%= x;
                try testing.expectEqual(want, t.rangeSum(lo, hi));
            };
        }
    }
}
// #endregion cross

test "a query that never looks below a node leaves the pending change where it was" {
    // The point of being lazy: asking about the whole range after a whole-range update touches one node.
    const xs = [_]i64{ 0, 0, 0, 0, 0, 0, 0, 0 };
    var sums: [32]i64 = undefined;
    var pending: [32]i64 = undefined;
    const t = LazySum.init(&sums, &pending, &xs);
    t.addRange(0, 8, 5);
    try testing.expectEqual(@as(i64, 5), t.pending[1]); // recorded at the root
    try testing.expectEqual(@as(i64, 40), t.rangeSum(0, 8)); // answered from the root, nothing pushed
    try testing.expectEqual(@as(i64, 5), t.pending[1]);

    // Asking about a part of it forces the change down one level.
    try testing.expectEqual(@as(i64, 20), t.rangeSum(0, 4));
    try testing.expectEqual(@as(i64, 0), t.pending[1]);
}
