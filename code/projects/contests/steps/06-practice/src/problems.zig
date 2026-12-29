//! Reference solutions for the practice problems of stage 1.
//!
//! Every one of these has a naive version that is correct and too slow, and a version that fits the stated budget.
//! The tests check the fast one against the naive one, which is the habit step 4 is about: a solution you only
//! checked against examples you chose yourself is a solution you have not checked.
//!
//! Each takes a mutable slice where sorting helps. A contest solution is allowed to destroy its input; saying so in
//! the signature is better than copying for tidiness and paying for the copy.

const std = @import("std");

// #region pairs
/// Problem 1. How many pairs i < j have xs[i] + xs[j] == target?
/// n up to 200000, so the n^2 answer is 2 * 10^10 and does not fit. Sort, then walk inwards from both ends.
pub fn pairsSummingTo(xs: []i64, target: i64) usize {
    if (xs.len < 2) return 0;
    std.mem.sort(i64, xs, {}, std.sort.asc(i64));
    var found: usize = 0;
    var low: usize = 0;
    var high: usize = xs.len - 1;
    while (low < high) {
        const sum = xs[low] + xs[high];
        if (sum < target) {
            low += 1;
        } else if (sum > target) {
            high -= 1;
        } else if (xs[low] == xs[high]) {
            // Everything from low to high is the same value, so every pair of them is a pair.
            const run = high - low + 1;
            found += run * (run - 1) / 2;
            break;
        } else {
            // Two runs of equal values, one at each end: every pairing across them sums to the target.
            var lo_run: usize = 1;
            while (low + lo_run < high and xs[low + lo_run] == xs[low]) lo_run += 1;
            var hi_run: usize = 1;
            while (high - hi_run > low and xs[high - hi_run] == xs[high]) hi_run += 1;
            found += lo_run * hi_run;
            low += lo_run;
            high -= hi_run;
        }
    }
    return found;
}
// #endregion pairs

/// The obvious version of problem 1, for the tests to check against.
pub fn pairsSummingToBrute(xs: []const i64, target: i64) usize {
    var found: usize = 0;
    for (xs, 0..) |a, i| for (xs[i + 1 ..]) |b| {
        if (a + b == target) found += 1;
    };
    return found;
}

// #region gap
/// Problem 2. The largest difference between neighbours once the values are in order.
/// n up to 200000. Comparing every pair is 2 * 10^10; sorting is 200000 * 18.
pub fn largestGap(xs: []i64) i64 {
    if (xs.len < 2) return 0;
    std.mem.sort(i64, xs, {}, std.sort.asc(i64));
    var best: i64 = 0;
    for (xs[1..], 0..) |x, i| best = @max(best, x - xs[i]);
    return best;
}
// #endregion gap

/// Problem 3. The longest run of one repeated value. One pass: O(n).
pub fn longestRun(xs: []const i64) usize {
    if (xs.len == 0) return 0;
    var best: usize = 1;
    var run: usize = 1;
    for (xs[1..], 0..) |x, i| {
        run = if (x == xs[i]) run + 1 else 1;
        best = @max(best, run);
    }
    return best;
}

/// Problem 4. How many different values are in the slice? Sort, then count the boundaries.
pub fn distinctCount(xs: []i64) usize {
    if (xs.len == 0) return 0;
    std.mem.sort(i64, xs, {}, std.sort.asc(i64));
    var n: usize = 1;
    for (xs[1..], 0..) |x, i| {
        if (x != xs[i]) n += 1;
    }
    return n;
}

/// Problem 5. The k-th smallest value, counting from 1. Returns null when k is outside the slice.
pub fn kthSmallest(xs: []i64, k: usize) ?i64 {
    if (k == 0 or k > xs.len) return null;
    std.mem.sort(i64, xs, {}, std.sort.asc(i64));
    return xs[k - 1];
}

/// Problem 6. The smallest sum of any two different elements. Needs only the two smallest, so one pass does it;
/// sorting would also fit, and is easier to get right.
pub fn smallestPairSum(xs: []const i64) ?i64 {
    if (xs.len < 2) return null;
    var smallest: i64 = @max(xs[0], xs[1]);
    var next: i64 = @min(xs[0], xs[1]);
    std.mem.swap(i64, &smallest, &next); // smallest holds the lower of the first two
    for (xs[2..]) |x| {
        if (x < smallest) {
            next = smallest;
            smallest = x;
        } else if (x < next) {
            next = x;
        }
    }
    return smallest + next;
}

/// The obvious version of problem 6.
pub fn smallestPairSumBrute(xs: []const i64) ?i64 {
    if (xs.len < 2) return null;
    var best: i64 = std.math.maxInt(i64);
    for (xs, 0..) |a, i| for (xs[i + 1 ..]) |b| {
        best = @min(best, a + b);
    };
    return best;
}

const testing = std.testing;

test "problem 1 agrees with the obvious version on random small cases" {
    var rng = std.Random.DefaultPrng.init(11);
    const r = rng.random();
    var buf: [12]i64 = undefined;
    for (0..3000) |_| {
        const len = r.intRangeAtMost(usize, 0, buf.len);
        for (buf[0..len]) |*x| x.* = r.intRangeAtMost(i64, -4, 4);
        const target = r.intRangeAtMost(i64, -8, 8);
        var copy: [12]i64 = buf;
        try testing.expectEqual(pairsSummingToBrute(buf[0..len], target), pairsSummingTo(copy[0..len], target));
    }
}

test "problem 1 on hand-worked cases, including repeated values" {
    var a = [_]i64{ 1, 2, 3, 4 };
    try testing.expectEqual(@as(usize, 2), pairsSummingTo(&a, 5)); // 1+4, 2+3
    var zeroes = [_]i64{ 0, 0, 0 };
    try testing.expectEqual(@as(usize, 3), pairsSummingTo(&zeroes, 0)); // every pair of the three
    var twos = [_]i64{ 2, 2, 2, 2 };
    try testing.expectEqual(@as(usize, 6), pairsSummingTo(&twos, 4)); // 4 choose 2
    var none = [_]i64{ 1, 1 };
    try testing.expectEqual(@as(usize, 0), pairsSummingTo(&none, 99));
}

test "problem 2: the gap is measured in sorted order, not input order" {
    var xs = [_]i64{ 10, 1, 7 };
    try testing.expectEqual(@as(i64, 6), largestGap(&xs)); // 1, 7, 10: gaps of 6 and 3
    var one = [_]i64{5};
    try testing.expectEqual(@as(i64, 0), largestGap(&one));
    var empty: [0]i64 = .{};
    try testing.expectEqual(@as(i64, 0), largestGap(&empty));
    var same = [_]i64{ 3, 3, 3 };
    try testing.expectEqual(@as(i64, 0), largestGap(&same));
}

test "problem 3: runs are counted in input order" {
    try testing.expectEqual(@as(usize, 3), longestRun(&[_]i64{ 1, 2, 2, 2, 1 }));
    try testing.expectEqual(@as(usize, 1), longestRun(&[_]i64{ 1, 2, 3 }));
    try testing.expectEqual(@as(usize, 0), longestRun(&.{}));
    try testing.expectEqual(@as(usize, 4), longestRun(&[_]i64{ 5, 5, 5, 5 }));
}

test "problem 4: distinct values" {
    var xs = [_]i64{ 4, 1, 4, 1, 9 };
    try testing.expectEqual(@as(usize, 3), distinctCount(&xs));
    var empty: [0]i64 = .{};
    try testing.expectEqual(@as(usize, 0), distinctCount(&empty));
    var one = [_]i64{7};
    try testing.expectEqual(@as(usize, 1), distinctCount(&one));
}

test "problem 5: k outside the slice has no answer" {
    var xs = [_]i64{ 5, 1, 3 };
    try testing.expectEqual(@as(?i64, 1), kthSmallest(&xs, 1));
    try testing.expectEqual(@as(?i64, 5), kthSmallest(&xs, 3));
    try testing.expectEqual(@as(?i64, null), kthSmallest(&xs, 0));
    try testing.expectEqual(@as(?i64, null), kthSmallest(&xs, 4));
}

test "problem 6 agrees with the obvious version, negatives included" {
    var rng = std.Random.DefaultPrng.init(23);
    const r = rng.random();
    var buf: [10]i64 = undefined;
    for (0..3000) |_| {
        const len = r.intRangeAtMost(usize, 0, buf.len);
        for (buf[0..len]) |*x| x.* = r.intRangeAtMost(i64, -50, 50);
        try testing.expectEqual(smallestPairSumBrute(buf[0..len]), smallestPairSum(buf[0..len]));
    }
    try testing.expectEqual(@as(?i64, null), smallestPairSum(&[_]i64{1}));
}
