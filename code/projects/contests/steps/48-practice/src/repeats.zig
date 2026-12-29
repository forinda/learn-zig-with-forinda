//! The LCP array, and the counting questions it answers.
//!
//! A suffix array alone sorts the suffixes. The LCP array says how much each adjacent pair shares, and that one
//! extra array is what turns the sorted order into answers: the longest repeated substring, how many distinct
//! substrings there are, the longest piece two strings have in common.
//!
//! Every one of those is a question with no short answer without it - which is the reason to build it.

const std = @import("std");
const suffix = @import("suffix.zig");

// #region kasai
/// `lcp[i]` = how many characters `sa[i]` and `sa[i+1]` share at the start. `lcp` has n-1 meaningful entries.
///
/// Kasai's algorithm, and the trick is the order: walk the suffixes by **position**, not by rank. When you move
/// from suffix `i` to suffix `i+1` you drop one character from the front, so the shared length with its
/// neighbour falls by at most 1. Carrying `k` across the loop and decrementing it makes the whole thing O(n),
/// where computing each entry from scratch would be O(n^2).
///
/// That bound is the same accounting as KMP and the Z function: a quantity that falls by at most 1 per step and
/// rises only when work is done.
pub fn buildLcp(s: []const u8, sa: []const u32, rank_of: []u32, lcp: []u32) void {
    const n = s.len;
    if (n == 0) return;
    std.debug.assert(rank_of.len >= n and lcp.len >= n);

    for (sa[0..n], 0..) |p, i| rank_of[p] = @intCast(i);

    var k: u32 = 0;
    for (0..n) |i| {
        if (rank_of[i] == n - 1) {
            k = 0;
            continue;
        }
        const j = sa[rank_of[i] + 1];
        while (i + k < n and j + k < n and s[i + k] == s[j + k]) k += 1;
        lcp[rank_of[i]] = k;
        if (k > 0) k -= 1;
    }
}
// #endregion kasai

// #region longest
/// The longest substring that appears at least twice: its length, and where it starts.
///
/// Two occurrences of the same substring are two suffixes sharing that prefix, and sorted suffixes put the
/// most similar ones next to each other. So the answer is simply the largest LCP entry - a maximum over an
/// array, once the array exists.
pub fn longestRepeated(s: []const u8, sa: []const u32, lcp: []const u32) struct { len: u32, at: u32 } {
    if (s.len < 2) return .{ .len = 0, .at = 0 };
    var best: u32 = 0;
    var at: u32 = 0;
    for (lcp[0 .. s.len - 1], 0..) |v, i| {
        if (v > best) {
            best = v;
            at = sa[i];
        }
    }
    return .{ .len = best, .at = at };
}
// #endregion longest

// #region distinct
/// How many distinct substrings `s` has.
///
/// Each suffix contributes its own length in prefixes, and `lcp[i]` of them were already contributed by the
/// previous suffix in sorted order. So the answer is the sum of lengths minus the sum of LCPs - which is
/// O(n log n) in total, against step 45's O(n^2).
pub fn distinctSubstrings(s: []const u8, sa: []const u32, lcp: []const u32) u64 {
    const n = s.len;
    if (n == 0) return 0;
    var total: u64 = 0;
    for (sa[0..n]) |p| total += n - p;
    for (lcp[0 .. n - 1]) |v| total -= v;
    return total;
}
// #endregion distinct

// #region common
/// The longest substring that `a` and `b` both contain.
///
/// Join them with a separator that appears in neither, build the suffix array, and look for the largest LCP
/// between two **adjacent suffixes that came from different halves**. The separator is what stops a candidate
/// spanning the join; checking which half each suffix came from is what stops the answer being a repeat inside
/// one string.
pub fn longestCommon(a: []const u8, b: []const u8, joined: []u8, sa: []u32, rank: []i32, next_rank: []i32, rank_of: []u32, lcp: []u32) struct { len: u32, at: u32 } {
    const total = a.len + 1 + b.len;
    std.debug.assert(joined.len >= total);
    @memcpy(joined[0..a.len], a);
    joined[a.len] = 1; // a separator that cannot appear in ordinary text
    @memcpy(joined[a.len + 1 ..][0..b.len], b);

    suffix.build(joined[0..total], sa, rank, next_rank);
    buildLcp(joined[0..total], sa, rank_of, lcp);

    var best: u32 = 0;
    var at: u32 = 0;
    for (lcp[0 .. total - 1], 0..) |v, i| {
        const left = sa[i] < a.len;
        const right = sa[i + 1] < a.len;
        if (left == right) continue; // same half, so not a shared substring
        if (v > best) {
            best = v;
            at = sa[i];
        }
    }
    return .{ .len = best, .at = at };
}
// #endregion common

const testing = std.testing;

const Buffers = struct {
    sa: [256]u32 = undefined,
    rank: [256]i32 = undefined,
    next_rank: [256]i32 = undefined,
    rank_of: [256]u32 = undefined,
    lcp: [256]u32 = undefined,
    joined: [256]u8 = undefined,
};

// #region worked
test "the LCP array of banana" {
    //   rank  position  suffix    shares with the next
    //      0         5  a         1   (with "ana")
    //      1         3  ana       3   (with "anana")
    //      2         1  anana     0   (with "banana")
    //      3         0  banana    0   (with "na")
    //      4         4  na        2   (with "nana")
    //      5         2  nana      -
    var b: Buffers = .{};
    const s = "banana";
    suffix.build(s, &b.sa, &b.rank, &b.next_rank);
    buildLcp(s, &b.sa, &b.rank_of, &b.lcp);
    try testing.expectEqualSlices(u32, &[_]u32{ 1, 3, 0, 0, 2 }, b.lcp[0..5]);
}
// #endregion worked

test "the longest repeated substring" {
    var b: Buffers = .{};
    const s = "banana";
    suffix.build(s, &b.sa, &b.rank, &b.next_rank);
    buildLcp(s, &b.sa, &b.rank_of, &b.lcp);
    const got = longestRepeated(s, &b.sa, &b.lcp);
    // "ana" appears at 1 and 3.
    try testing.expectEqual(@as(u32, 3), got.len);
    try testing.expectEqualStrings("ana", s[got.at .. got.at + got.len]);
}

test "a string with nothing repeated" {
    var b: Buffers = .{};
    const s = "abcdef";
    suffix.build(s, &b.sa, &b.rank, &b.next_rank);
    buildLcp(s, &b.sa, &b.rank_of, &b.lcp);
    try testing.expectEqual(@as(u32, 0), longestRepeated(s, &b.sa, &b.lcp).len);
}

test "counting distinct substrings, by hand" {
    var b: Buffers = .{};
    for ([_]struct { s: []const u8, want: u64 }{
        .{ .s = "abc", .want = 6 },
        .{ .s = "aaa", .want = 3 },
        .{ .s = "aba", .want = 5 },
        .{ .s = "banana", .want = 15 },
    }) |case| {
        suffix.build(case.s, &b.sa, &b.rank, &b.next_rank);
        buildLcp(case.s, &b.sa, &b.rank_of, &b.lcp);
        try testing.expectEqual(case.want, distinctSubstrings(case.s, &b.sa, &b.lcp));
    }
}

test "the longest piece two strings share" {
    var b: Buffers = .{};
    const got = longestCommon("banana", "ananas", &b.joined, &b.sa, &b.rank, &b.next_rank, &b.rank_of, &b.lcp);
    try testing.expectEqual(@as(u32, 5), got.len);
    try testing.expectEqualStrings("anana", b.joined[got.at .. got.at + got.len]);

    // Nothing in common at all.
    const none = longestCommon("abc", "xyz", &b.joined, &b.sa, &b.rank, &b.next_rank, &b.rank_of, &b.lcp);
    try testing.expectEqual(@as(u32, 0), none.len);
}

// #region cross
test "the LCP array agrees with comparing each adjacent pair directly" {
    var rng = std.Random.DefaultPrng.init(4774);
    const r = rng.random();
    var b: Buffers = .{};
    var s: [100]u8 = undefined;

    for (0..800) |_| {
        const n = r.intRangeAtMost(usize, 1, 100);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
        suffix.build(s[0..n], &b.sa, &b.rank, &b.next_rank);
        buildLcp(s[0..n], &b.sa, &b.rank_of, &b.lcp);

        for (0..n - 1) |i| {
            const x = b.sa[i];
            const y = b.sa[i + 1];
            var want: u32 = 0;
            while (x + want < n and y + want < n and s[x + want] == s[y + want]) want += 1;
            try testing.expectEqual(want, b.lcp[i]);
        }
    }
}

test "the longest repeated substring agrees with trying every pair of positions" {
    var rng = std.Random.DefaultPrng.init(8558);
    const r = rng.random();
    var b: Buffers = .{};
    var s: [60]u8 = undefined;

    for (0..600) |_| {
        const n = r.intRangeAtMost(usize, 2, 60);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');
        suffix.build(s[0..n], &b.sa, &b.rank, &b.next_rank);
        buildLcp(s[0..n], &b.sa, &b.rank_of, &b.lcp);
        const got = longestRepeated(s[0..n], &b.sa, &b.lcp);

        // The independent answer: the longest shared prefix over every pair of distinct positions.
        var want: u32 = 0;
        for (0..n) |i| {
            for (i + 1..n) |j| {
                var k: u32 = 0;
                while (j + k < n and s[i + k] == s[j + k]) k += 1;
                want = @max(want, k);
            }
        }
        try testing.expectEqual(want, got.len);
        // And that the reported place really does hold a substring occurring twice.
        if (got.len > 0) {
            var occurrences: usize = 0;
            for (0..n - got.len + 1) |i| {
                if (std.mem.eql(u8, s[i .. i + got.len], s[got.at .. got.at + got.len])) occurrences += 1;
            }
            try testing.expect(occurrences >= 2);
        }
    }
}

test "the two ways of counting distinct substrings agree" {
    var rng = std.Random.DefaultPrng.init(1551);
    const r = rng.random();
    var b: Buffers = .{};
    var s: [40]u8 = undefined;

    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();

    for (0..300) |_| {
        _ = arena.reset(.retain_capacity);
        const gpa = arena.allocator();
        const n = r.intRangeAtMost(usize, 1, 40);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');

        suffix.build(s[0..n], &b.sa, &b.rank, &b.next_rank);
        buildLcp(s[0..n], &b.sa, &b.rank_of, &b.lcp);
        const got = distinctSubstrings(s[0..n], &b.sa, &b.lcp);

        var set = std.StringHashMap(void).init(gpa);
        for (0..n) |i| {
            for (i + 1..n + 1) |j| try set.put(s[i..j], {});
        }
        try testing.expectEqual(@as(u64, set.count()), got);
    }
}

test "the longest common substring agrees with trying every substring of one in the other" {
    var rng = std.Random.DefaultPrng.init(2662);
    const r = rng.random();
    var b: Buffers = .{};
    var a: [40]u8 = undefined;
    var c: [40]u8 = undefined;

    for (0..400) |_| {
        const alen = r.intRangeAtMost(usize, 1, 40);
        const clen = r.intRangeAtMost(usize, 1, 40);
        for (a[0..alen]) |*x| x.* = r.intRangeAtMost(u8, 'a', 'c');
        for (c[0..clen]) |*x| x.* = r.intRangeAtMost(u8, 'a', 'c');

        const got = longestCommon(a[0..alen], c[0..clen], &b.joined, &b.sa, &b.rank, &b.next_rank, &b.rank_of, &b.lcp);

        var want: u32 = 0;
        for (0..alen) |i| {
            for (i + 1..alen + 1) |j| {
                if (std.mem.indexOf(u8, c[0..clen], a[i..j]) != null) {
                    want = @max(want, @as(u32, @intCast(j - i)));
                }
            }
        }
        try testing.expectEqual(want, got.len);
    }
}
// #endregion cross
