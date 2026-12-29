//! Reference solutions for the practice problems of stage 3.
//!
//! Each one is about picking the structure, not writing it: the structures are already in fenwick.zig and lazy.zig.
//! Reading the constraints and saying "prefix table", "Fenwick", "segment tree" or "sparse table" is the skill, and
//! it is the one these are built to exercise.

const std = @import("std");
const Fenwick = @import("fenwick.zig").Fenwick;
const LazySum = @import("lazy.zig").LazySum;

/// Problem 1. Range sums on an array that never changes. A prefix table, and nothing more.
///
/// Fill `prefix`, which is one longer than `xs`, so that `prefix[i]` is the total of the first `i` values.
pub fn buildPrefix(xs: []const i64, prefix: []i64) void {
    std.debug.assert(prefix.len == xs.len + 1);
    prefix[0] = 0;
    for (xs, 0..) |x, i| prefix[i + 1] = prefix[i] +% x;
}

/// Answer one query against a table `buildPrefix` already filled. Two reads and a subtraction.
///
/// Building and querying are separate on purpose: the problem says the array never changes, so the table is built
/// once and every query is O(1). Rebuilding inside this function would make `q` queries O(nq) and throw away the
/// whole point of the structure.
pub fn staticRangeSum(prefix: []const i64, lo: usize, hi: usize) i64 {
    return prefix[hi] -% prefix[lo];
}

/// Problem 2. Range sums with point updates. A Fenwick tree.
/// Applies every update in order, then answers every query, writing the answers into `answers`.
pub fn updatesAndQueries(
    count: usize,
    tree: []i64,
    updates: []const [2]i64,
    queries: []const [2]usize,
    answers: []i64,
) void {
    const f = Fenwick.init(tree[0 .. count + 1]);
    for (updates) |u| f.add(@intCast(u[0]), u[1]);
    for (queries, 0..) |q, i| answers[i] = f.rangeSum(q[0], q[1]);
}

// #region inversions
/// Problem 5. How many pairs `i < j` have `xs[i] > xs[j]`?
///
/// The classic use of a Fenwick tree that is not about sums at all. Walk the values left to right, keeping a count
/// of how many of each value have been seen. For each new value, the ones already seen that are larger than it are
/// exactly the inversions it closes - and "how many seen so far are larger than v" is a range sum over counts.
///
/// `ranks` must hold each value's position in sorted order, 0-based, which is what makes the counts indexable.
pub fn countInversions(ranks: []const u32, distinct: usize, tree: []i64) u64 {
    const f = Fenwick.init(tree[0 .. distinct + 1]);
    var inversions: u64 = 0;
    for (ranks, 0..) |rank, seen| {
        // Of the `seen` values already placed, how many were this one or smaller?
        const not_larger = f.prefixSum(rank + 1);
        inversions += seen - @as(u64, @intCast(not_larger));
        f.add(rank, 1);
    }
    return inversions;
}
// #endregion inversions

/// The obvious version of problem 5.
pub fn countInversionsBrute(xs: []const i64) u64 {
    var inversions: u64 = 0;
    for (xs, 0..) |a, i| for (xs[i + 1 ..]) |b| {
        if (a > b) inversions += 1;
    };
    return inversions;
}

/// Problem 3. The smallest value in a range, on an array that never changes, asked very many times.
/// One level of a sparse table is enough to show the idea; the full table is in step 17.
pub fn staticRangeMin(xs: []const i64, lo: usize, hi: usize) i64 {
    var best: i64 = std.math.maxInt(i64);
    for (xs[lo..hi]) |x| best = @min(best, x);
    return best;
}

/// Problem 4. Add to a range, then total a range. Lazy propagation.
pub fn rangeAddRangeSum(
    xs: []const i64,
    sums: []i64,
    pending: []i64,
    adds: []const [3]i64,
    queries: []const [2]usize,
    answers: []i64,
) void {
    const t = LazySum.init(sums, pending, xs);
    for (adds) |a| t.addRange(@intCast(a[0]), @intCast(a[1]), a[2]);
    for (queries, 0..) |q, i| answers[i] = t.rangeSum(q[0], q[1]);
}

// #region descend
/// Problem 6. The smallest `count` for which the total of the first `count` values is at least `target`,
/// where every value is non-negative. Null if the whole array never reaches it.
///
/// The obvious answer asks `prefixSum` for each count in turn, or binary-searches it: log n queries of log n each.
/// A Fenwick tree can be walked directly instead, trying one bit of the answer at a time from the top down, which
/// is a single log n descent.
///
/// The total of every value must fit in an i64, not only each value on its own. `Fenwick.fill` adds with wrapping,
/// so a total past the limit silently becomes negative, the comparison below then reads as "this block is small
/// enough", and `remaining -= ...` overflows: a trap in Debug and ReleaseSafe, a wrong answer in ReleaseFast.
/// With values bounded by `v` and a length of `n`, that means `n * v` must fit; a wider tree type is the fix when
/// it does not.
pub fn firstPrefixAtLeast(f: Fenwick, target: i64) ?usize {
    if (target <= 0) return 0;
    var position: usize = 0;
    var remaining = target;
    var step = std.math.floorPowerOfTwo(usize, @max(f.len(), 1));
    while (step > 0) : (step /= 2) {
        const next = position + step;
        if (next <= f.len() and f.tree[next] < remaining) {
            position = next;
            remaining -= f.tree[next];
        }
    }
    // `position` is now the largest count whose total is still under the target.
    return if (position >= f.len()) null else position + 1;
}
// #endregion descend

const testing = std.testing;

test "problem 1: one table, many queries" {
    const xs = [_]i64{ 3, 1, 4, 1, 5 };
    var prefix: [6]i64 = undefined;
    buildPrefix(&xs, &prefix); // once
    try testing.expectEqualSlices(i64, &[_]i64{ 0, 3, 4, 8, 9, 14 }, &prefix);

    try testing.expectEqual(@as(i64, 14), staticRangeSum(&prefix, 0, 5));
    try testing.expectEqual(@as(i64, 5), staticRangeSum(&prefix, 1, 3));
    try testing.expectEqual(@as(i64, 0), staticRangeSum(&prefix, 2, 2));
}

test "problem 6: the largest total the descent can take" {
    // The precondition is that the total fits in an i64, not merely each value. At the limit it still works.
    const xs = [_]i64{ std.math.maxInt(i64) - 1, 1 };
    var tree: [3]i64 = undefined;
    const f = Fenwick.init(&tree);
    f.fill(&xs);
    try testing.expectEqual(@as(?usize, 1), firstPrefixAtLeast(f, 1));
    // The total is exactly maxInt, so every target an i64 can hold is reachable and none of them returns null.
    try testing.expectEqual(@as(?usize, 2), firstPrefixAtLeast(f, std.math.maxInt(i64)));
}

test "problem 2: updates land before the queries are answered" {
    var tree: [6]i64 = undefined;
    const updates = [_][2]i64{ .{ 0, 5 }, .{ 2, 3 }, .{ 0, -2 } }; // index 0 ends at 3, index 2 at 3
    const queries = [_][2]usize{ .{ 0, 1 }, .{ 0, 3 }, .{ 1, 2 } };
    var answers: [3]i64 = undefined;
    updatesAndQueries(5, &tree, &updates, &queries, &answers);
    try testing.expectEqualSlices(i64, &[_]i64{ 3, 6, 0 }, &answers);
}

test "problem 4: a range add then a range total" {
    const xs = [_]i64{ 1, 1, 1, 1 };
    var sums: [16]i64 = undefined;
    var pending: [16]i64 = undefined;
    const adds = [_][3]i64{ .{ 1, 3, 10 } }; // 1, 11, 11, 1
    const queries = [_][2]usize{ .{ 0, 4 }, .{ 1, 3 }, .{ 3, 4 } };
    var answers: [3]i64 = undefined;
    rangeAddRangeSum(&xs, &sums, &pending, &adds, &queries, &answers);
    try testing.expectEqualSlices(i64, &[_]i64{ 24, 22, 1 }, &answers);
}

test "problem 5: a worked example and the sorted and reversed extremes" {
    // 2, 1 is one inversion. 3, 2, 1 is three: every pair.
    try testing.expectEqual(@as(u64, 1), countInversionsBrute(&[_]i64{ 2, 1 }));
    try testing.expectEqual(@as(u64, 3), countInversionsBrute(&[_]i64{ 3, 2, 1 }));
    try testing.expectEqual(@as(u64, 0), countInversionsBrute(&[_]i64{ 1, 2, 3 }));
}

test "problem 5 agrees with the obvious version on random arrays" {
    const n = 14;
    var xs: [n]i64 = undefined;
    var ranks: [n]u32 = undefined;
    var sorted: [n]i64 = undefined;
    var tree: [n + 1]i64 = undefined;

    var rng = std.Random.DefaultPrng.init(61);
    const r = rng.random();
    for (0..2000) |_| {
        // Small range on purpose: repeated values are where a rank-based method goes wrong.
        for (&xs) |*x| x.* = r.intRangeAtMost(i64, 0, 5);
        @memcpy(&sorted, &xs);
        std.mem.sort(i64, &sorted, {}, std.sort.asc(i64));
        for (xs, 0..) |x, i| ranks[i] = @intCast(std.sort.lowerBound(i64, &sorted, x, order));

        try testing.expectEqual(countInversionsBrute(&xs), countInversions(&ranks, n, &tree));
    }
}

/// `lowerBound` calls this as `order(key, item)` and wants the key's order against the item, so the arguments go in
/// that order. Reversed, it reports every pair equal, the search walks the wrong way, and the rank it returns can be
/// the array's length - which is one past the Fenwick tree's last slot.
fn order(context: i64, item: i64) std.math.Order {
    return std.math.order(context, item);
}

test "problem 6: the first prefix to reach the target" {
    const xs = [_]i64{ 2, 0, 3, 5 }; // prefixes 2, 2, 5, 10
    var tree: [5]i64 = undefined;
    const f = Fenwick.init(&tree);
    f.fill(&xs);

    try testing.expectEqual(@as(?usize, 0), firstPrefixAtLeast(f, 0));
    try testing.expectEqual(@as(?usize, 1), firstPrefixAtLeast(f, 1));
    try testing.expectEqual(@as(?usize, 1), firstPrefixAtLeast(f, 2));
    try testing.expectEqual(@as(?usize, 3), firstPrefixAtLeast(f, 3)); // index 1 adds nothing
    try testing.expectEqual(@as(?usize, 4), firstPrefixAtLeast(f, 10));
    try testing.expectEqual(@as(?usize, null), firstPrefixAtLeast(f, 11));
}

test "problem 6 agrees with asking for each prefix in turn" {
    const n = 40;
    var xs: [n]i64 = undefined;
    var tree: [n + 1]i64 = undefined;
    var rng = std.Random.DefaultPrng.init(77);
    const r = rng.random();

    for (0..500) |_| {
        for (&xs) |*x| x.* = r.intRangeAtMost(i64, 0, 9); // zeroes included: they must not move the answer
        const f = Fenwick.init(&tree);
        f.fill(&xs);
        var total: i64 = 0;
        for (xs) |x| total += x;

        var target: i64 = 0;
        while (target <= total + 2) : (target += 1) {
            var want: ?usize = null;
            var running: i64 = 0;
            if (target <= 0) {
                want = 0;
            } else for (xs, 0..) |x, i| {
                running += x;
                if (running >= target) {
                    want = i + 1;
                    break;
                }
            }
            try testing.expectEqual(want, firstPrefixAtLeast(f, target));
        }
    }
}
