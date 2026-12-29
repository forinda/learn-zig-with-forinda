//! Reference solutions for the practice problems of stage 8.
//!
//! Each problem names a tool. The difficulty is in picking it: four of these could be solved by hashing, and
//! three of those are better solved exactly.

const std = @import("std");
const borders = @import("borders.zig");
const zfunc = @import("zfunc.zig");
const suffix = @import("suffix.zig");
const repeats = @import("repeats.zig");
const hashing = @import("hashing.zig");

// #region rotation
/// Problem 1. Is `b` a rotation of `a`?
///
/// `b` is a rotation of `a` exactly when `b` occurs in `a + a`. One line of insight and then step 44's matcher,
/// which is the shape most of these problems have.
pub fn isRotation(a: []const u8, b: []const u8, doubled: []u8, border: []usize, out: []usize) bool {
    if (a.len != b.len) return false;
    if (a.len == 0) return true;
    @memcpy(doubled[0..a.len], a);
    @memcpy(doubled[a.len..][0..a.len], a);
    return borders.findAll(doubled[0 .. a.len * 2], b, border, out) > 0;
}
// #endregion rotation

// #region borders
/// Problem 2. Every length that is both a prefix and a suffix of `s`, longest first.
///
/// Follow the border chain: `border[n-1]`, then `border[that - 1]`, and so on. Each step gives the next shorter
/// border, because the longest border of a border is the next longest border of the whole.
pub fn allBorders(s: []const u8, border: []usize, out: []usize) usize {
    if (s.len == 0) return 0;
    borders.prefixFunction(s, border);
    var count: usize = 0;
    var len = border[s.len - 1];
    while (len > 0) {
        out[count] = len;
        count += 1;
        len = border[len - 1];
    }
    return count;
}
// #endregion borders

// #region palindrome
/// Problem 3. The fewest characters to add to the **end** of `s` to make it a palindrome.
///
/// The answer is `n` minus the longest palindromic **suffix** of `s`. Found with the prefix function of
/// `reverse(s) + separator + s`: its last value is the length of the longest prefix of the reversed string that
/// is a suffix of the original - which is exactly the longest palindromic suffix.
pub fn addsToPalindrome(s: []const u8, joined: []u8, border: []usize) usize {
    const n = s.len;
    if (n == 0) return 0;
    for (0..n) |i| joined[i] = s[n - 1 - i];
    joined[n] = 1;
    @memcpy(joined[n + 1 ..][0..n], s);
    const total = 2 * n + 1;
    borders.prefixFunction(joined[0..total], border);
    return n - border[total - 1];
}
// #endregion palindrome

// #region common
/// Problem 4. The longest substring two strings share.
pub fn longestShared(a: []const u8, b: []const u8, joined: []u8, sa: []u32, rank: []i32, next_rank: []i32, rank_of: []u32, lcp: []u32) u32 {
    return repeats.longestCommon(a, b, joined, sa, rank, next_rank, rank_of, lcp).len;
}
// #endregion common

// #region distinct
/// Problem 5. How many distinct substrings `s` has.
pub fn countDistinct(s: []const u8, sa: []u32, rank: []i32, next_rank: []i32, rank_of: []u32, lcp: []u32) u64 {
    suffix.build(s, sa, rank, next_rank);
    repeats.buildLcp(s, sa, rank_of, lcp);
    return repeats.distinctSubstrings(s, sa, lcp);
}
// #endregion distinct

// #region repeated
/// Problem 6. The longest substring appearing at least `k` times.
///
/// With the LCP array this is a sliding window: a substring appears `k` times exactly when `k` suffixes share
/// it, and those suffixes are adjacent in sorted order - so the answer is the largest **minimum** over any
/// window of `k - 1` consecutive LCP entries.
///
/// Reading "largest minimum over a window" and reaching for a sort is the trap. A monotonic queue does it in
/// one pass, which is stage 2's tool arriving in stage 8's problem.
pub fn longestAppearingTimes(s: []const u8, k: usize, sa: []u32, rank: []i32, next_rank: []i32, rank_of: []u32, lcp: []u32, queue: []usize) u32 {
    const n = s.len;
    if (k <= 1) return @intCast(n);
    if (k > n) return 0;

    suffix.build(s, sa, rank, next_rank);
    repeats.buildLcp(s, sa, rank_of, lcp);

    const window = k - 1;
    var head: usize = 0;
    var tail: usize = 0;
    var best: u32 = 0;

    for (0..n - 1) |i| {
        while (tail > head and lcp[queue[tail - 1]] >= lcp[i]) tail -= 1;
        queue[tail] = i;
        tail += 1;
        if (i >= window and queue[head] + window <= i) head += 1;
        if (i + 1 >= window) best = @max(best, lcp[queue[head]]);
    }
    return best;
}
// #endregion repeated

const testing = std.testing;

test "problem 1: rotations" {
    var doubled: [64]u8 = undefined;
    var border: [64]usize = undefined;
    var out: [64]usize = undefined;

    try testing.expect(isRotation("abcde", "cdeab", &doubled, &border, &out));
    try testing.expect(isRotation("aaaa", "aaaa", &doubled, &border, &out));
    try testing.expect(isRotation("abc", "abc", &doubled, &border, &out)); // a rotation by 0
    try testing.expect(!isRotation("abcde", "abced", &doubled, &border, &out));
    try testing.expect(!isRotation("abc", "abcd", &doubled, &border, &out)); // different lengths
}

test "problem 1 agrees with rotating the string by every amount" {
    var rng = std.Random.DefaultPrng.init(1357);
    const r = rng.random();
    var a: [20]u8 = undefined;
    var b: [20]u8 = undefined;
    var doubled: [64]u8 = undefined;
    var border: [64]usize = undefined;
    var out: [64]usize = undefined;

    for (0..2000) |_| {
        const n = r.intRangeAtMost(usize, 1, 20);
        for (a[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
        for (b[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');

        var want = false;
        for (0..n) |shift| {
            var matches = true;
            for (0..n) |i| {
                if (a[(i + shift) % n] != b[i]) matches = false;
            }
            if (matches) want = true;
        }
        try testing.expectEqual(want, isRotation(a[0..n], b[0..n], &doubled, &border, &out));
    }
}

test "problem 2: all borders" {
    var border: [32]usize = undefined;
    var out: [32]usize = undefined;

    // "abacaba": borders are "abacaba"[0..3] = "aba" and "a".
    var count = allBorders("abacaba", &border, &out);
    try testing.expectEqualSlices(usize, &[_]usize{ 3, 1 }, out[0..count]);

    // "aaaa": 3, 2, 1.
    count = allBorders("aaaa", &border, &out);
    try testing.expectEqualSlices(usize, &[_]usize{ 3, 2, 1 }, out[0..count]);

    // "abcd": none.
    count = allBorders("abcd", &border, &out);
    try testing.expectEqual(@as(usize, 0), count);
}

test "problem 2 agrees with checking every length" {
    var rng = std.Random.DefaultPrng.init(2468);
    const r = rng.random();
    var s: [30]u8 = undefined;
    var border: [30]usize = undefined;
    var out: [30]usize = undefined;

    for (0..1500) |_| {
        const n = r.intRangeAtMost(usize, 1, 30);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
        const count = allBorders(s[0..n], &border, &out);

        var want: [30]usize = undefined;
        var wanted: usize = 0;
        var len = n - 1;
        while (len > 0) : (len -= 1) {
            if (std.mem.eql(u8, s[0..len], s[n - len .. n])) {
                want[wanted] = len;
                wanted += 1;
            }
        }
        try testing.expectEqualSlices(usize, want[0..wanted], out[0..count]);
    }
}

test "problem 3: characters to add for a palindrome" {
    var joined: [128]u8 = undefined;
    var border: [128]usize = undefined;

    try testing.expectEqual(@as(usize, 0), addsToPalindrome("aba", &joined, &border));
    try testing.expectEqual(@as(usize, 0), addsToPalindrome("a", &joined, &border));
    // "ab" -> "aba", one character.
    try testing.expectEqual(@as(usize, 1), addsToPalindrome("ab", &joined, &border));
    // "abcd" -> "abcdcba", three.
    try testing.expectEqual(@as(usize, 3), addsToPalindrome("abcd", &joined, &border));
}

test "problem 3 agrees with finding the longest palindromic suffix by scanning" {
    var rng = std.Random.DefaultPrng.init(3579);
    const r = rng.random();
    var s: [30]u8 = undefined;
    var joined: [128]u8 = undefined;
    var border: [128]usize = undefined;

    for (0..1500) |_| {
        const n = r.intRangeAtMost(usize, 1, 30);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');

        var longest: usize = 0;
        for (0..n) |from| {
            const part = s[from..n];
            var is_palindrome = true;
            for (0..part.len / 2) |i| {
                if (part[i] != part[part.len - 1 - i]) is_palindrome = false;
            }
            if (is_palindrome and part.len > longest) longest = part.len;
        }
        try testing.expectEqual(n - longest, addsToPalindrome(s[0..n], &joined, &border));
    }
}

test "problem 6: the longest substring appearing k times" {
    var sa: [64]u32 = undefined;
    var rank: [64]i32 = undefined;
    var next_rank: [64]i32 = undefined;
    var rank_of: [64]u32 = undefined;
    var lcp: [64]u32 = undefined;
    var queue: [64]usize = undefined;

    // "banana": "ana" appears twice, "a" three times, "na" twice.
    const s = "banana";
    try testing.expectEqual(@as(u32, 3), longestAppearingTimes(s, 2, &sa, &rank, &next_rank, &rank_of, &lcp, &queue));
    try testing.expectEqual(@as(u32, 1), longestAppearingTimes(s, 3, &sa, &rank, &next_rank, &rank_of, &lcp, &queue));
    try testing.expectEqual(@as(u32, 0), longestAppearingTimes(s, 4, &sa, &rank, &next_rank, &rank_of, &lcp, &queue));
}

// #region kcross
test "problem 6 agrees with counting every substring's occurrences" {
    var rng = std.Random.DefaultPrng.init(4680);
    const r = rng.random();
    var s: [40]u8 = undefined;
    var sa: [64]u32 = undefined;
    var rank: [64]i32 = undefined;
    var next_rank: [64]i32 = undefined;
    var rank_of: [64]u32 = undefined;
    var lcp: [64]u32 = undefined;
    var queue: [64]usize = undefined;

    for (0..400) |_| {
        const n = r.intRangeAtMost(usize, 1, 40);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');
        const k = r.intRangeAtMost(usize, 2, 5);

        const got = longestAppearingTimes(s[0..n], k, &sa, &rank, &next_rank, &rank_of, &lcp, &queue);

        // The independent answer: for each substring, count how often it occurs.
        var want: u32 = 0;
        for (0..n) |i| {
            for (i + 1..n + 1) |j| {
                const part = s[i..j];
                var occurrences: usize = 0;
                for (0..n - part.len + 1) |at| {
                    if (std.mem.eql(u8, s[at .. at + part.len], part)) occurrences += 1;
                }
                if (occurrences >= k) want = @max(want, @as(u32, @intCast(part.len)));
            }
        }
        try testing.expectEqual(want, got);
    }
}
// #endregion kcross
