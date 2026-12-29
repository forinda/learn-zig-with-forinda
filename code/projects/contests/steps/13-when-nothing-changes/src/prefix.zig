//! Range sums when the array never changes.
//!
//! Part 5 built this already. It is here as the baseline the rest of the stage is measured against, because it is
//! the fastest possible answer to the query - and the worst possible answer to an update.

const std = @import("std");

// #region build
/// `out[i]` becomes the total of the first `i` values, so `out[0]` is 0 and `out[xs.len]` is everything.
///
/// One longer than the input on purpose: it removes every special case from `rangeSum`, which would otherwise need
/// to ask whether the range starts at the beginning.
pub fn build(xs: []const i64, out: []i64) []i64 {
    std.debug.assert(out.len >= xs.len + 1);
    out[0] = 0;
    for (xs, 0..) |x, i| out[i + 1] = out[i] +% x;
    return out[0 .. xs.len + 1];
}
// #endregion build

// #region query
/// The total of `xs[lo..hi]`, in two reads and a subtraction however long the range is.
pub fn rangeSum(prefix: []const i64, lo: usize, hi: usize) i64 {
    std.debug.assert(lo <= hi and hi < prefix.len);
    return prefix[hi] -% prefix[lo];
}
// #endregion query

/// The obvious version, for the tests to check against.
pub fn rangeSumBrute(xs: []const i64, lo: usize, hi: usize) i64 {
    var total: i64 = 0;
    for (xs[lo..hi]) |x| total +%= x;
    return total;
}

const testing = std.testing;

test "a worked example" {
    const xs = [_]i64{ 3, 1, 4, 1, 5 };
    var buf: [6]i64 = undefined;
    const p = build(&xs, &buf);
    try testing.expectEqualSlices(i64, &[_]i64{ 0, 3, 4, 8, 9, 14 }, p);
    try testing.expectEqual(@as(i64, 14), rangeSum(p, 0, 5)); // everything
    try testing.expectEqual(@as(i64, 5), rangeSum(p, 1, 3)); // 1 + 4
    try testing.expectEqual(@as(i64, 0), rangeSum(p, 2, 2)); // an empty range
}

test "every range of a random array matches the obvious answer" {
    var rng = std.Random.DefaultPrng.init(3);
    const r = rng.random();
    var xs: [40]i64 = undefined;
    var buf: [41]i64 = undefined;
    for (0..50) |_| {
        for (&xs) |*x| x.* = r.intRangeAtMost(i64, -100, 100);
        const p = build(&xs, &buf);
        for (0..xs.len + 1) |lo| for (lo..xs.len + 1) |hi| {
            try testing.expectEqual(rangeSumBrute(&xs, lo, hi), rangeSum(p, lo, hi));
        };
    }
}

test "an empty array has one prefix, and its only range is empty" {
    const xs = [_]i64{};
    var buf: [1]i64 = undefined;
    const p = build(&xs, &buf);
    try testing.expectEqual(@as(usize, 1), p.len);
    try testing.expectEqual(@as(i64, 0), rangeSum(p, 0, 0));
}

test "negative values, where a running total goes down as well as up" {
    const xs = [_]i64{ -5, 10, -3 };
    var buf: [4]i64 = undefined;
    const p = build(&xs, &buf);
    try testing.expectEqual(@as(i64, 2), rangeSum(p, 0, 3)); // -5 + 10 - 3
    try testing.expectEqual(@as(i64, 5), rangeSum(p, 0, 2)); // -5 + 10
    try testing.expectEqual(@as(i64, -3), rangeSum(p, 2, 3));
    // The prefix table itself dips below zero, which is why it holds i64 and not a count.
    try testing.expectEqualSlices(i64, &[_]i64{ 0, -5, 5, 2 }, p);
}
