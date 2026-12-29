//! Range minimums in two reads, when the array never changes.
//!
//! A segment tree answers a minimum in log n. A sparse table answers it in *one comparison*, by giving up updates
//! entirely and spending O(n log n) memory up front.
//!
//! What makes it possible is that `min` is idempotent: `min(a, a) == a`, so overlapping blocks may be combined
//! without counting anything twice. Any range can therefore be covered by exactly two blocks whose lengths are the
//! same power of two - one anchored at each end, overlapping in the middle as much as they like.
//!
//! A sum cannot do this. Overlapping two blocks of a sum double-counts the middle, which is why sums need either a
//! prefix table or a tree.

const std = @import("std");

/// `table[k]` holds the minimum of every block of length `2^k`.
pub const SparseMin = struct {
    table: [][]i64,
    count: usize,

    /// `levels` must be at least `floor(log2(count)) + 1` rows, each at least `count` long.
    pub fn init(levels: [][]i64, xs: []const i64) SparseMin {
        const count = xs.len;
        std.debug.assert(count > 0);
        const depth = std.math.log2_int(usize, count) + 1;
        std.debug.assert(levels.len >= depth);

        @memcpy(levels[0][0..count], xs);
        var k: usize = 1;
        while (k < depth) : (k += 1) {
            const half = @as(usize, 1) << @intCast(k - 1);
            const span = half * 2;
            if (count < span) break;
            for (0..count - span + 1) |i| {
                levels[k][i] = @min(levels[k - 1][i], levels[k - 1][i + half]);
            }
        }
        return .{ .table = levels[0..depth], .count = count };
    }

    // #region query
    /// The smallest value in `[from, to)`, in one comparison however wide the range.
    ///
    /// Take the largest power of two that fits in the range, then cover the range with two blocks of that length:
    /// one starting at `from`, one ending at `to`. They overlap in the middle, and because `min` does not care how
    /// often it sees a value, the overlap costs nothing.
    pub fn query(self: SparseMin, from: usize, to: usize) i64 {
        std.debug.assert(from < to and to <= self.count);
        const k = std.math.log2_int(usize, to - from);
        const block = @as(usize, 1) << @intCast(k);
        return @min(self.table[k][from], self.table[k][to - block]);
    }
    // #endregion query
};

const testing = std.testing;

fn bruteMin(xs: []const i64, lo: usize, hi: usize) i64 {
    var best: i64 = std.math.maxInt(i64);
    for (xs[lo..hi]) |x| best = @min(best, x);
    return best;
}

/// Room for a table over `n` values.
fn levelsFor(comptime n: usize, storage: *[20][n]i64, rows: *[20][]i64) [][]i64 {
    for (0..20) |k| rows[k] = &storage[k];
    return rows;
}

test "a worked example" {
    const xs = [_]i64{ 3, 1, 4, 1, 5, 9, 2, 6 };
    var storage: [20][8]i64 = undefined;
    var rows: [20][]i64 = undefined;
    const t = SparseMin.init(levelsFor(8, &storage, &rows), &xs);

    try testing.expectEqual(@as(i64, 1), t.query(0, 8));
    try testing.expectEqual(@as(i64, 3), t.query(0, 1)); // one value
    try testing.expectEqual(@as(i64, 1), t.query(1, 3)); // 1, 4
    try testing.expectEqual(@as(i64, 2), t.query(5, 8)); // 9, 2, 6
    try testing.expectEqual(@as(i64, 4), t.query(2, 3));
}

// #region cross
test "every range of every size agrees with the obvious answer" {
    inline for ([_]usize{ 1, 2, 3, 5, 8, 17, 32, 33 }) |n| {
        var xs: [n]i64 = undefined;
        var storage: [20][n]i64 = undefined;
        var rows: [20][]i64 = undefined;
        var rng = std.Random.DefaultPrng.init(n + 100);
        const r = rng.random();
        for (0..20) |_| {
            for (&xs) |*x| x.* = r.intRangeAtMost(i64, -50, 50);
            const t = SparseMin.init(levelsFor(n, &storage, &rows), &xs);
            for (0..n) |lo| for (lo + 1..n + 1) |hi| {
                try testing.expectEqual(bruteMin(&xs, lo, hi), t.query(lo, hi));
            };
        }
    }
}
// #endregion cross

test "every value the same, where the overlap is most obviously harmless" {
    const xs = [_]i64{ 7, 7, 7, 7, 7 };
    var storage: [20][5]i64 = undefined;
    var rows: [20][]i64 = undefined;
    const t = SparseMin.init(levelsFor(5, &storage, &rows), &xs);
    for (0..5) |lo| for (lo + 1..6) |hi| {
        try testing.expectEqual(@as(i64, 7), t.query(lo, hi));
    };
}

test "a range of three is covered by two blocks of two, which overlap in the middle" {
    // The middle value is counted twice and the answer is still right. That is idempotence doing the work.
    const xs = [_]i64{ 9, 1, 9 };
    var storage: [20][3]i64 = undefined;
    var rows: [20][]i64 = undefined;
    const t = SparseMin.init(levelsFor(3, &storage, &rows), &xs);
    try testing.expectEqual(@as(i64, 1), t.query(0, 3));
}
