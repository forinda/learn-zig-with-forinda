//! The longest increasing subsequence, and the second idea of this stage: sometimes the recurrence is not the
//! fastest way to compute the recurrence's answer.
//!
//! Pick numbers out of a list, in order, each larger than the last. How many can you pick?
//!
//! The recurrence is the obvious one and gives O(n^2). Then a second algorithm gets the same answer in
//! O(n log n) by keeping something that is **not** the table - and the page's honesty problem is that the
//! faster one looks nothing like the recurrence it computes.

const std = @import("std");

// #region recurrence
/// The recurrence.
///
///     longest(i) = the longest increasing subsequence that ENDS at index i
///     longest(i) = 1 + max over j < i with a[j] < a[i] of longest(j),  or 1 if there is no such j
///
/// The answer is the largest `longest(i)`. Note the shape of the state: "ending at i", not "within the first i".
/// Picking the wrong one of those two is the most common way to get stuck on this problem, because "within the
/// first i" does not give you enough to extend - you need to know what the last element *was*.
pub fn quadratic(a: []const i64, longest: []u32) u32 {
    std.debug.assert(longest.len >= a.len);
    var answer: u32 = 0;
    for (a, 0..) |x, i| {
        longest[i] = 1;
        for (a[0..i], 0..) |y, j| {
            if (y < x and longest[j] + 1 > longest[i]) longest[i] = longest[j] + 1;
        }
        answer = @max(answer, longest[i]);
    }
    return answer;
}
// #endregion recurrence

// #region patience
/// The same answer in O(n log n), by keeping the smallest possible tail for each length.
///
/// `tails[k]` is the smallest value that any increasing subsequence of length `k + 1` can end with. That array
/// is sorted - a longer subsequence cannot end lower than a shorter one - so each new value is placed by binary
/// search: it replaces the first tail it is not larger than, or extends the array.
///
/// What it is **not** is a table of the recurrence's answers. `tails` is not `longest` and its entries are not
/// subsequences; it is a different object that happens to have the same length as the answer. That is why this
/// algorithm is hard to derive from the recurrence and easy to verify against it.
pub fn fast(a: []const i64, tails: []i64) u32 {
    var len: usize = 0;
    for (a) |x| {
        // The first tail that is >= x. Everything before it is strictly smaller.
        const at = lowerBound(tails[0..len], x);
        tails[at] = x;
        if (at == len) len += 1;
    }
    return @intCast(len);
}

/// The first index whose value is >= `x`, or the slice's length.
fn lowerBound(sorted: []const i64, x: i64) usize {
    var lo: usize = 0;
    var hi: usize = sorted.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (sorted[mid] < x) lo = mid + 1 else hi = mid;
    }
    return lo;
}
// #endregion patience

// #region recover
/// The longest subsequence itself, not only its length.
///
/// The fast version's `tails` cannot be read back as a subsequence - its entries come from different places in
/// the list and need not be increasing in the order they were written. Recovering the actual picks needs the
/// position each value took, recorded as it goes, and then a walk back from the last one.
///
/// Returns the length, and writes the indices of the picks into `out`.
pub fn recover(a: []const i64, tails: []i64, at_length: []usize, came: []usize, out: []usize) u32 {
    var len: usize = 0;
    for (a, 0..) |x, i| {
        const at = lowerBound(tails[0..len], x);
        tails[at] = x;
        at_length[at] = i;
        came[i] = if (at > 0) at_length[at - 1] else i;
        if (at == len) len += 1;
    }
    if (len == 0) return 0;

    var i = at_length[len - 1];
    var k = len;
    while (k > 0) {
        k -= 1;
        out[k] = i;
        i = came[i];
    }
    return @intCast(len);
}
// #endregion recover

const testing = std.testing;

test "a worked example" {
    // 3 1 4 1 5 9 2 6: one longest is 1 4 5 9, or 1 4 5 6, both of length 4.
    const a = [_]i64{ 3, 1, 4, 1, 5, 9, 2, 6 };
    var longest: [8]u32 = undefined;
    var tails: [8]i64 = undefined;
    try testing.expectEqual(@as(u32, 4), quadratic(&a, &longest));
    try testing.expectEqual(@as(u32, 4), fast(&a, &tails));
}

test "an empty list, one element, and an all-decreasing list" {
    var longest: [4]u32 = undefined;
    var tails: [4]i64 = undefined;
    try testing.expectEqual(@as(u32, 0), quadratic(&[_]i64{}, &longest));
    try testing.expectEqual(@as(u32, 0), fast(&[_]i64{}, &tails));
    try testing.expectEqual(@as(u32, 1), quadratic(&[_]i64{7}, &longest));
    try testing.expectEqual(@as(u32, 1), fast(&[_]i64{7}, &tails));
    const down = [_]i64{ 4, 3, 2, 1 };
    try testing.expectEqual(@as(u32, 1), quadratic(&down, &longest));
    try testing.expectEqual(@as(u32, 1), fast(&down, &tails));
}

// #region equal
test "equal values do not count as increasing" {
    // Strictly increasing: 2 2 2 has a longest of 1, not 3. The lowerBound is what enforces it - a version
    // using upperBound would answer 3 and would be solving the non-decreasing problem instead.
    const a = [_]i64{ 2, 2, 2 };
    var longest: [3]u32 = undefined;
    var tails: [3]i64 = undefined;
    try testing.expectEqual(@as(u32, 1), quadratic(&a, &longest));
    try testing.expectEqual(@as(u32, 1), fast(&a, &tails));
}
// #endregion equal

// #region cross
test "the fast version agrees with the recurrence on random lists" {
    var rng = std.Random.DefaultPrng.init(4321);
    const r = rng.random();

    for (0..2000) |_| {
        var a: [40]i64 = undefined;
        const n = r.intRangeAtMost(usize, 0, 40);
        // A small range on purpose, so ties are common - ties are where the two can disagree.
        for (a[0..n]) |*x| x.* = r.intRangeAtMost(i64, 0, 12);

        var longest: [40]u32 = undefined;
        var tails: [40]i64 = undefined;
        const spec = quadratic(a[0..n], &longest);
        const got = fast(a[0..n], &tails);
        try testing.expectEqual(spec, got);
    }
}

test "the recovered indices really are an increasing subsequence of that length" {
    // Checking the length matches is not enough: the picks have to be in order and increasing.
    var rng = std.Random.DefaultPrng.init(5678);
    const r = rng.random();

    for (0..2000) |_| {
        var a: [40]i64 = undefined;
        const n = r.intRangeAtMost(usize, 0, 40);
        for (a[0..n]) |*x| x.* = r.intRangeAtMost(i64, 0, 50);

        var tails: [40]i64 = undefined;
        var at_length: [40]usize = undefined;
        var came: [40]usize = undefined;
        var out: [40]usize = undefined;
        const len = recover(a[0..n], &tails, &at_length, &came, &out);

        var longest: [40]u32 = undefined;
        try testing.expectEqual(quadratic(a[0..n], &longest), len);

        // `1..0` is not an empty range in Zig, it overflows - so an empty list needs the guard.
        if (len > 0) for (1..len) |k| {
            try testing.expect(out[k - 1] < out[k]); // in order
            try testing.expect(a[out[k - 1]] < a[out[k]]); // increasing
        };
    }
}
// #endregion cross
