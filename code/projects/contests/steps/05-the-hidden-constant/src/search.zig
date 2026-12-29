//! Finding a value in a sorted slice, two ways with different growth rates and different constants.

const std = @import("std");

// #region linear
/// Walk from the front. O(n) comparisons, but every one of them reads the next address in memory, which is the
/// pattern a processor is best at: it has already fetched the cache line before the comparison asks for it.
pub fn linear(xs: []const i32, want: i32) bool {
    for (xs) |x| if (x == want) return true;
    return false;
}
// #endregion linear

// #region binary
/// Halve the range each time. O(log n) comparisons, but each one lands somewhere unrelated to the last, so a large
/// slice pays for a cache miss on nearly every step.
pub fn binary(xs: []const i32, want: i32) bool {
    var low: usize = 0;
    var high: usize = xs.len;
    while (low < high) {
        const mid = low + (high - low) / 2; // not (low + high) / 2, which can overflow on large indices
        if (xs[mid] == want) return true;
        if (xs[mid] < want) low = mid + 1 else high = mid;
    }
    return false;
}
// #endregion binary

test "both searches agree on a sorted slice, present or missing" {
    const xs = [_]i32{ 1, 3, 5, 7, 9, 11 };
    for ([_]i32{ 0, 1, 2, 3, 5, 10, 11, 12 }) |want| {
        try std.testing.expectEqual(linear(&xs, want), binary(&xs, want));
    }
}

test "the ends and the empty slice, where an off-by-one would show" {
    const xs = [_]i32{ 2, 4, 6 };
    try std.testing.expect(binary(&xs, 2)); // first
    try std.testing.expect(binary(&xs, 6)); // last
    try std.testing.expect(!binary(&xs, 1)); // before the first
    try std.testing.expect(!binary(&xs, 7)); // past the last
    try std.testing.expect(!binary(&.{}, 1));
    try std.testing.expect(!linear(&.{}, 1));
}

test "a slice with one element, and one with repeats" {
    try std.testing.expect(binary(&[_]i32{5}, 5));
    try std.testing.expect(!binary(&[_]i32{5}, 4));
    const repeats = [_]i32{ 1, 1, 1, 2, 2 };
    try std.testing.expect(binary(&repeats, 1));
    try std.testing.expect(binary(&repeats, 2));
    try std.testing.expect(!binary(&repeats, 3));
}

test "the two agree on every value across a generated slice" {
    // Even numbers only, so every odd value is a miss: half the queries exercise the not-found path.
    var xs: [257]i32 = undefined;
    for (&xs, 0..) |*x, i| x.* = @intCast(i * 2);
    var want: i32 = -2;
    while (want <= 520) : (want += 1) {
        try std.testing.expectEqual(linear(&xs, want), binary(&xs, want));
    }
}
