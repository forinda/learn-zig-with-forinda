//! The largest sum of any run of adjacent numbers, three ways: the obvious one, the fast one, and a wrong one.
//!
//! The wrong one is here on purpose. It is the mistake almost everyone makes on this problem, it passes every
//! example you would think to write by hand, and the next step's stress test finds it in under a second.

const std = @import("std");

// #region brute
/// Every run, added up: O(n^2) and obviously right, which is the only property it needs.
pub fn brute(xs: []const i64) i64 {
    if (xs.len == 0) return 0;
    var best: i64 = std.math.minInt(i64);
    for (0..xs.len) |i| {
        var sum: i64 = 0;
        for (xs[i..]) |x| {
            sum += x;
            best = @max(best, sum);
        }
    }
    return best;
}
// #endregion brute

// #region fast
/// Kadane's algorithm: one pass. The best run ending here is either this number alone, or this number added to the
/// best run ending just before it - whichever is larger.
pub fn fast(xs: []const i64) i64 {
    if (xs.len == 0) return 0;
    var best: i64 = xs[0];
    var ending_here: i64 = xs[0];
    for (xs[1..]) |x| {
        ending_here = @max(x, ending_here + x);
        best = @max(best, ending_here);
    }
    return best;
}
// #endregion fast

// #region buggy
/// The same idea, written the way it usually gets written first. It starts both running totals at zero, which
/// quietly allows the empty run - so when every number is negative it answers 0 instead of the least bad one.
pub fn buggy(xs: []const i64) i64 {
    var best: i64 = 0;
    var ending_here: i64 = 0;
    for (xs) |x| {
        ending_here = @max(0, ending_here + x);
        best = @max(best, ending_here);
    }
    return best;
}
// #endregion buggy

test "the three agree on cases anyone would write by hand" {
    const cases = [_][]const i64{
        &.{ 1, 2, 3 },
        &.{ -1, 5, -1 },
        &.{ 4, -1, 4 },
        &.{ 2, -5, 7, 1 },
        &.{10},
    };
    for (cases) |xs| {
        try std.testing.expectEqual(brute(xs), fast(xs));
        try std.testing.expectEqual(brute(xs), buggy(xs)); // it passes all of these
    }
}

test "hand-worked answers, so the tests do not only compare two guesses" {
    // 2, -5, 7, 1: the best run is 7 + 1 = 8, better than 2 alone and better than 2 - 5 + 7 + 1 = 5.
    try std.testing.expectEqual(@as(i64, 8), fast(&[_]i64{ 2, -5, 7, 1 }));
    // 4, -1, 4: taking the -1 to join the fours gives 7, better than either 4 alone.
    try std.testing.expectEqual(@as(i64, 7), fast(&[_]i64{ 4, -1, 4 }));
}

test "all negative: this is where the usual mistake shows" {
    const xs = [_]i64{ -5, -2, -9 };
    try std.testing.expectEqual(@as(i64, -2), brute(&xs));
    try std.testing.expectEqual(@as(i64, -2), fast(&xs));
    try std.testing.expectEqual(@as(i64, 0), buggy(&xs)); // the empty run, which the problem does not allow
}

test "a single negative number is the smallest case that breaks it" {
    try std.testing.expectEqual(@as(i64, -7), fast(&[_]i64{-7}));
    try std.testing.expectEqual(@as(i64, 0), buggy(&[_]i64{-7}));
}
