//! The prefix function, and matching in linear time.
//!
//! The question behind KMP is not "how do I match faster" but "what did the failed comparison tell me?"
//!
//! When the obvious scan fails at position k of the pattern, it has just learned that the previous k characters
//! of the text match the pattern's first k characters. Restarting one character along throws that away. The
//! prefix function is what you need to keep it.

const std = @import("std");

// #region border
/// `border[i]` = the length of the longest proper prefix of `pattern[0..i+1]` that is also a suffix of it.
///
/// "Proper" means shorter than the whole thing, which is what stops the answer being trivially `i + 1`.
///
/// The loop looks quadratic and is not. `k` rises by at most 1 per character, so it can fall by at most n in
/// total across the whole run - the inner while loop is amortised O(1), which is the same accounting as a stack
/// whose pushes bound its pops.
pub fn prefixFunction(pattern: []const u8, border: []usize) void {
    std.debug.assert(border.len >= pattern.len);
    if (pattern.len == 0) return;
    border[0] = 0;
    var k: usize = 0;
    for (1..pattern.len) |i| {
        while (k > 0 and pattern[i] != pattern[k]) k = border[k - 1];
        if (pattern[i] == pattern[k]) k += 1;
        border[i] = k;
    }
}
// #endregion border

// #region match
/// Every position where `pattern` occurs in `text`. Returns how many were written.
///
/// The same loop as the prefix function, run against the text instead of the pattern. On a mismatch it consults
/// `border` to find how much of the match it can keep, rather than starting over - so the text pointer never
/// goes backwards, and the whole thing is O(n + m) with no hashing and no chance of being wrong.
pub fn findAll(text: []const u8, pattern: []const u8, border: []usize, out: []usize) usize {
    if (pattern.len == 0 or pattern.len > text.len) return 0;
    prefixFunction(pattern, border);

    var count: usize = 0;
    var k: usize = 0;
    for (text, 0..) |c, i| {
        while (k > 0 and c != pattern[k]) k = border[k - 1];
        if (c == pattern[k]) k += 1;
        if (k == pattern.len) {
            out[count] = i + 1 - pattern.len;
            count += 1;
            k = border[k - 1]; // keep going, so overlapping matches are found too
        }
    }
    return count;
}
// #endregion match

// #region period
/// The shortest string whose repetition gives `pattern`, or `pattern.len` when there is none.
///
/// This falls straight out of the prefix function and is the reason it is worth having even when you are not
/// matching anything: `n - border[n-1]` is the period, and it divides n exactly when the string really is a
/// repetition.
pub fn shortestPeriod(pattern: []const u8, border: []usize) usize {
    if (pattern.len == 0) return 0;
    prefixFunction(pattern, border);
    const period = pattern.len - border[pattern.len - 1];
    return if (pattern.len % period == 0) period else pattern.len;
}
// #endregion period

const testing = std.testing;

// #region worked
test "the prefix function on a worked example" {
    // a b a b c a b a b a
    // 0 0 1 2 0 1 2 3 4 3
    //
    // At index 8 the answer is 4: "abab" is both a prefix and a suffix of "ababcababa"[0..9] = "ababcabab".
    // At index 9 it drops to 3, because adding the final 'a' leaves only "aba" matching.
    var border: [16]usize = undefined;
    prefixFunction("ababcababa", &border);
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 0, 1, 2, 0, 1, 2, 3, 4, 3 }, border[0..10]);
}
// #endregion worked

test "a string of one repeated letter" {
    var border: [8]usize = undefined;
    prefixFunction("aaaaa", &border);
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 1, 2, 3, 4 }, border[0..5]);
}

test "a string with no repeated structure at all" {
    var border: [8]usize = undefined;
    prefixFunction("abcde", &border);
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 0, 0, 0, 0 }, border[0..5]);
}

test "matching, including overlaps" {
    var border: [8]usize = undefined;
    var out: [16]usize = undefined;

    try testing.expectEqual(@as(usize, 3), findAll("aaaa", "aa", &border, &out));
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 1, 2 }, out[0..3]);

    try testing.expectEqual(@as(usize, 3), findAll("abababab", "abab", &border, &out));
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 2, 4 }, out[0..3]);
}

test "shortest period" {
    var border: [32]usize = undefined;
    try testing.expectEqual(@as(usize, 2), shortestPeriod("ababab", &border));
    try testing.expectEqual(@as(usize, 1), shortestPeriod("aaaa", &border));
    try testing.expectEqual(@as(usize, 5), shortestPeriod("abcde", &border));
    // "ababa" has border 3, so period 2 - but 5 % 2 is not 0, so it is NOT a repetition of "ab".
    try testing.expectEqual(@as(usize, 5), shortestPeriod("ababa", &border));
}

// #region cross
test "the prefix function agrees with checking every prefix-suffix pair directly" {
    var rng = std.Random.DefaultPrng.init(1221);
    const r = rng.random();
    var pattern: [40]u8 = undefined;
    var border: [40]usize = undefined;

    for (0..800) |_| {
        const n = r.intRangeAtMost(usize, 1, 40);
        for (pattern[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b'); // two letters: lots of structure
        prefixFunction(pattern[0..n], &border);

        for (0..n) |i| {
            // The definition, checked by trying every proper length from longest down.
            var want: usize = 0;
            var len = i; // proper, so at most i
            while (len > 0) : (len -= 1) {
                if (std.mem.eql(u8, pattern[0..len], pattern[i + 1 - len .. i + 1])) {
                    want = len;
                    break;
                }
            }
            try testing.expectEqual(want, border[i]);
        }
    }
}

test "matching agrees with the obvious scan, and is exact where hashing is probable" {
    var rng = std.Random.DefaultPrng.init(3443);
    const r = rng.random();
    var text: [300]u8 = undefined;
    var pattern: [10]u8 = undefined;
    var border: [10]usize = undefined;
    var out: [300]usize = undefined;

    for (0..800) |_| {
        for (&text) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
        const plen = r.intRangeAtMost(usize, 1, 10);
        for (pattern[0..plen]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');

        const count = findAll(&text, pattern[0..plen], &border, &out);

        var want: [300]usize = undefined;
        var wanted: usize = 0;
        for (0..text.len - plen + 1) |i| {
            if (std.mem.eql(u8, text[i .. i + plen], pattern[0..plen])) {
                want[wanted] = i;
                wanted += 1;
            }
        }
        try testing.expectEqual(wanted, count);
        try testing.expectEqualSlices(usize, want[0..wanted], out[0..count]);
    }
}
// #endregion cross
