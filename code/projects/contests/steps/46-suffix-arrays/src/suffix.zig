//! The suffix array: every suffix of a string, sorted.
//!
//! Sorting n suffixes with a plain comparison sort is O(n^2 log n), because each comparison can scan the whole
//! string. The whole technique is one idea for avoiding that: sort by the first 1 character, then use those
//! ranks to sort by the first 2, then 4, then 8. Each doubling is one sort of pairs of small numbers, and there
//! are log n of them.
//!
//! What you get is a structure that answers "does this pattern occur" by binary search, and - with the LCP array
//! of the next step - several counting questions that have no other short answer.

const std = @import("std");

// #region doubling
/// Fill `sa` with the starting positions of `s`'s suffixes, in sorted order.
///
/// `rank[i]` is the position of suffix `i` among all suffixes when compared by their first `k` characters;
/// each round doubles `k`. Two suffixes compared by their first `2k` characters are compared by the pair
/// (rank of the first k, rank of the next k) - and both of those are already known from the previous round.
/// That is the whole algorithm.
///
/// A sentinel smaller than every character would normally be appended; instead, a suffix that runs off the end
/// is given rank -1 for its second half, which has the same effect without changing the string.
pub fn build(s: []const u8, sa: []u32, rank: []i32, next_rank: []i32) void {
    const n = s.len;
    std.debug.assert(sa.len >= n and rank.len >= n and next_rank.len >= n);
    if (n == 0) return;

    for (0..n) |i| {
        sa[i] = @intCast(i);
        rank[i] = s[i];
    }
    const Ctx = struct {
        r: []const i32,
        fn lessThan(ctx: @This(), a: u32, b: u32) bool {
            return ctx.r[a] < ctx.r[b];
        }
    };
    std.mem.sort(u32, sa[0..n], Ctx{ .r = rank[0..n] }, Ctx.lessThan);
    compress(sa[0..n], rank[0..n], next_rank[0..n], n, 0);

    var k: usize = 1;
    while (k < n) : (k *= 2) {
        const Pair = struct {
            r: []const i32,
            k: usize,
            n: usize,
            fn second(ctx: @This(), i: u32) i32 {
                return if (i + ctx.k < ctx.n) ctx.r[i + ctx.k] else -1;
            }
            fn lessThan(ctx: @This(), a: u32, b: u32) bool {
                if (ctx.r[a] != ctx.r[b]) return ctx.r[a] < ctx.r[b];
                return second(ctx, a) < second(ctx, b);
            }
        };
        const ctx = Pair{ .r = rank[0..n], .k = k, .n = n };
        std.mem.sort(u32, sa[0..n], ctx, Pair.lessThan);
        compress(sa[0..n], rank[0..n], next_rank[0..n], n, k);
        // Every suffix already has its own rank: further doubling cannot change the order.
        if (rank[sa[n - 1]] == @as(i32, @intCast(n - 1))) break;
    }
}

/// Turn the sorted order back into ranks, giving equal suffixes equal ranks.
fn compress(sa: []const u32, rank: []i32, next_rank: []i32, n: usize, k: usize) void {
    next_rank[sa[0]] = 0;
    var r: i32 = 0;
    for (1..n) |i| {
        const a = sa[i - 1];
        const b = sa[i];
        const a_second: i32 = if (a + k < n and k > 0) rank[a + k] else -1;
        const b_second: i32 = if (b + k < n and k > 0) rank[b + k] else -1;
        const same = rank[a] == rank[b] and (k == 0 or a_second == b_second);
        if (!same) r += 1;
        next_rank[b] = r;
    }
    @memcpy(rank[0..n], next_rank[0..n]);
}
// #endregion doubling

// #region search
/// Does `pattern` occur in `s`? Binary search over the sorted suffixes.
///
/// A suffix array turns substring search into prefix search: `pattern` occurs in `s` exactly when some suffix
/// starts with it, and the suffixes are sorted, so the ones starting with `pattern` form a contiguous block.
/// O(m log n) with no preprocessing of the pattern at all.
pub fn countOccurrences(s: []const u8, sa: []const u32, pattern: []const u8) usize {
    if (pattern.len == 0 or pattern.len > s.len) return 0;
    const lo = lowerBound(s, sa, pattern, false);
    const hi = lowerBound(s, sa, pattern, true);
    return hi - lo;
}

/// The first index whose suffix is at least `pattern` (or strictly greater, when `after` is set).
fn lowerBound(s: []const u8, sa: []const u32, pattern: []const u8, after: bool) usize {
    var lo: usize = 0;
    var hi: usize = s.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        const suffix = s[sa[mid]..];
        const take = @min(suffix.len, pattern.len);
        const cmp = std.mem.order(u8, suffix[0..take], pattern);
        // A suffix shorter than the pattern but matching as far as it goes sorts before it.
        const before = switch (cmp) {
            .lt => true,
            .gt => false,
            .eq => if (suffix.len < pattern.len) true else after,
        };
        if (before) lo = mid + 1 else hi = mid;
    }
    return lo;
}
// #endregion search

const testing = std.testing;

// #region worked
test "the suffix array of banana" {
    // The suffixes, sorted:
    //   5 a
    //   3 ana
    //   1 anana
    //   0 banana
    //   4 na
    //   2 nana
    const s = "banana";
    var sa: [8]u32 = undefined;
    var rank: [8]i32 = undefined;
    var next_rank: [8]i32 = undefined;
    build(s, &sa, &rank, &next_rank);
    try testing.expectEqualSlices(u32, &[_]u32{ 5, 3, 1, 0, 4, 2 }, sa[0..6]);
}
// #endregion worked

test "one letter repeated gives the suffixes in reverse order of position" {
    const s = "aaaa";
    var sa: [8]u32 = undefined;
    var rank: [8]i32 = undefined;
    var next_rank: [8]i32 = undefined;
    build(s, &sa, &rank, &next_rank);
    // "a" < "aa" < "aaa" < "aaaa", so the shortest - the last position - comes first.
    try testing.expectEqualSlices(u32, &[_]u32{ 3, 2, 1, 0 }, sa[0..4]);
}

test "searching" {
    const s = "banana";
    var sa: [8]u32 = undefined;
    var rank: [8]i32 = undefined;
    var next_rank: [8]i32 = undefined;
    build(s, &sa, &rank, &next_rank);

    try testing.expectEqual(@as(usize, 3), countOccurrences(s, sa[0..6], "a"));
    try testing.expectEqual(@as(usize, 2), countOccurrences(s, sa[0..6], "an"));
    try testing.expectEqual(@as(usize, 2), countOccurrences(s, sa[0..6], "na"));
    try testing.expectEqual(@as(usize, 1), countOccurrences(s, sa[0..6], "banana"));
    try testing.expectEqual(@as(usize, 0), countOccurrences(s, sa[0..6], "x"));
    try testing.expectEqual(@as(usize, 0), countOccurrences(s, sa[0..6], "bananas"));
}

// #region cross
test "the suffix array agrees with sorting the suffixes outright" {
    var rng = std.Random.DefaultPrng.init(2442);
    const r = rng.random();
    var s: [80]u8 = undefined;
    var sa: [80]u32 = undefined;
    var rank: [80]i32 = undefined;
    var next_rank: [80]i32 = undefined;
    var want: [80]u32 = undefined;

    for (0..1000) |_| {
        const n = r.intRangeAtMost(usize, 1, 80);
        // Two letters, so there are many ties and the doubling has real work to do.
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');

        build(s[0..n], &sa, &rank, &next_rank);

        for (0..n) |i| want[i] = @intCast(i);
        const Ctx = struct {
            text: []const u8,
            fn lessThan(ctx: @This(), a: u32, b: u32) bool {
                return std.mem.order(u8, ctx.text[a..], ctx.text[b..]) == .lt;
            }
        };
        std.mem.sort(u32, want[0..n], Ctx{ .text = s[0..n] }, Ctx.lessThan);

        try testing.expectEqualSlices(u32, want[0..n], sa[0..n]);
    }
}

test "counting occurrences agrees with the obvious scan" {
    var rng = std.Random.DefaultPrng.init(6886);
    const r = rng.random();
    var s: [120]u8 = undefined;
    var pattern: [6]u8 = undefined;
    var sa: [120]u32 = undefined;
    var rank: [120]i32 = undefined;
    var next_rank: [120]i32 = undefined;

    for (0..1000) |_| {
        const n = r.intRangeAtMost(usize, 1, 120);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');
        build(s[0..n], &sa, &rank, &next_rank);

        const plen = r.intRangeAtMost(usize, 1, 6);
        for (pattern[0..plen]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');

        var want: usize = 0;
        if (plen <= n) {
            for (0..n - plen + 1) |i| {
                if (std.mem.eql(u8, s[i .. i + plen], pattern[0..plen])) want += 1;
            }
        }
        try testing.expectEqual(want, countOccurrences(s[0..n], sa[0..n], pattern[0..plen]));
    }
}
// #endregion cross
