//! Reading a growth rate off real timings.
//!
//! The budget arithmetic predicts a growth rate. This checks it: double the input, and the time should multiply by
//! a factor the growth rate decides. If it does not, one of your two beliefs about the program is wrong.

const std = @import("std");

/// What a timing ratio says the growth rate is, when the input size doubled.
///
/// Doubling n multiplies the work by 2 for a linear pass, by a little over 2 for n log n, and by 4 for a quadratic
/// one. Those are far enough apart to tell from a measurement; n log n and n are not, which is why they share a
/// verdict here rather than pretending to a precision the timing does not have.
pub const Verdict = enum {
    flat,
    linear_ish,
    quadratic,
    worse,

    pub fn label(v: Verdict) []const u8 {
        return switch (v) {
            .flat => "flat (log n or constant)",
            .linear_ish => "linear-ish (n or n log n)",
            .quadratic => "quadratic",
            .worse => "worse than quadratic",
        };
    }
};

// #region verdict
/// Read a verdict from the factor the time grew by when the input size doubled.
///
/// The boundaries sit between the rates rather than on them, so ordinary measurement noise does not move the
/// answer: a linear pass measuring 2.3 instead of 2.0 still reads as linear.
pub fn verdict(ratio: f64) Verdict {
    if (ratio < 1.4) return .flat;
    if (ratio < 3.0) return .linear_ish;
    if (ratio < 6.0) return .quadratic;
    return .worse;
}

// #endregion verdict

/// Count the pairs whose sum is zero, the slow way: every pair, so n^2 / 2 of them.
pub fn zeroPairsQuadratic(xs: []const i64) usize {
    var found: usize = 0;
    for (xs, 0..) |a, i| for (xs[i + 1 ..]) |b| {
        if (a + b == 0) found += 1;
    };
    return found;
}

/// Add up a slice: one pass, so n of them.
pub fn total(xs: []const i64) i64 {
    var sum: i64 = 0;
    for (xs) |x| sum +%= x;
    return sum;
}

test "a doubling ratio reads as the growth rate that produced it" {
    try std.testing.expectEqual(Verdict.flat, verdict(1.0));
    try std.testing.expectEqual(Verdict.linear_ish, verdict(2.0));
    try std.testing.expectEqual(Verdict.linear_ish, verdict(2.3)); // a noisy linear pass
    try std.testing.expectEqual(Verdict.quadratic, verdict(4.0));
    try std.testing.expectEqual(Verdict.quadratic, verdict(3.6)); // a noisy quadratic one
    try std.testing.expectEqual(Verdict.worse, verdict(8.0));
}

test "the boundaries sit between the growth rates, not on them" {
    // 2.0 and 4.0 are what the rates predict; neither should be within a rounding error of a boundary.
    try std.testing.expectEqual(Verdict.linear_ish, verdict(2.9));
    try std.testing.expectEqual(Verdict.quadratic, verdict(3.1));
    try std.testing.expectEqual(Verdict.quadratic, verdict(5.9));
}

test "both counts agree with hand-worked answers" {
    const xs = [_]i64{ 1, -1, 2, -2, 0, 3 };
    // pairs summing to zero: (1,-1), (2,-2). 0 pairs with nothing else, since 0+0 needs two zeroes.
    try std.testing.expectEqual(@as(usize, 2), zeroPairsQuadratic(&xs));
    try std.testing.expectEqual(@as(i64, 3), total(&xs));
    try std.testing.expectEqual(@as(usize, 0), zeroPairsQuadratic(&.{}));
    try std.testing.expectEqual(@as(i64, 0), total(&.{}));
}

test "two zeroes are a pair, and three zeroes are three pairs" {
    try std.testing.expectEqual(@as(usize, 1), zeroPairsQuadratic(&[_]i64{ 0, 0 }));
    try std.testing.expectEqual(@as(usize, 3), zeroPairsQuadratic(&[_]i64{ 0, 0, 0 }));
}
