//! The Z function: for each position, how far it agrees with the start.
//!
//! `z[i]` is the length of the longest common prefix of the string and the string starting at `i`. It answers a
//! different question from step 44's prefix function - "how far does position i agree with the start" rather
//! than "what is the longest border" - and most problems are easier with one than the other.
//!
//! It is also the clearer of the two to derive, because the thing being reused is visible: a window `[l, r)`
//! already known to match the start.

const std = @import("std");

// #region z
/// Fill `z` so that `z[i]` is the longest common prefix of `s` and `s[i..]`.
///
/// `z[0]` is set to the whole length by convention, since the string trivially agrees with itself.
///
/// The window `[l, r)` is the match furthest to the right found so far: `s[l..r]` equals `s[0..r-l]`. Inside it,
/// position `i` corresponds to position `i - l` of the start, so `z[i - l]` is already known - and is correct
/// here as long as it does not run past `r`. Past `r` nothing is known, so comparisons start from scratch.
///
/// Each comparison that succeeds pushes `r` forward, and `r` never goes back. So the total work is O(n), for the
/// same reason KMP is: the expensive loop is bounded by a quantity that only increases.
pub fn zFunction(s: []const u8, z: []usize) void {
    std.debug.assert(z.len >= s.len);
    if (s.len == 0) return;
    z[0] = s.len;

    var l: usize = 0;
    var r: usize = 0;
    for (1..s.len) |i| {
        var k: usize = 0;
        if (i < r) {
            // Inside the window: reuse what the matching position at the start already told us, but never
            // claim more than the window guarantees.
            k = @min(r - i, z[i - l]);
        }
        while (i + k < s.len and s[k] == s[i + k]) k += 1;
        z[i] = k;
        if (i + k > r) {
            l = i;
            r = i + k;
        }
    }
}
// #endregion z

// #region find
/// Every position where `pattern` occurs in `text`, using the Z function of `pattern + sentinel + text`.
///
/// The sentinel must not appear in either string: without it the Z values could run past the join and report a
/// match that spans the boundary. Picking 0 works for text, and the function asserts it.
pub fn findAll(text: []const u8, pattern: []const u8, joined: []u8, z: []usize, out: []usize) usize {
    if (pattern.len == 0 or pattern.len > text.len) return 0;
    const total = pattern.len + 1 + text.len;
    std.debug.assert(joined.len >= total and z.len >= total);

    @memcpy(joined[0..pattern.len], pattern);
    joined[pattern.len] = 0;
    @memcpy(joined[pattern.len + 1 ..][0..text.len], text);
    for (pattern) |c| std.debug.assert(c != 0);
    for (text) |c| std.debug.assert(c != 0);

    zFunction(joined[0..total], z);

    var count: usize = 0;
    for (pattern.len + 1..total) |i| {
        if (z[i] == pattern.len) {
            out[count] = i - pattern.len - 1;
            count += 1;
        }
    }
    return count;
}
// #endregion find

// #region distinct
/// How many distinct substrings `s` has.
///
/// Add characters one at a time. When the string grows to `s[0..k]`, the new substrings are exactly the suffixes
/// of it that did not already appear - and the number that did appear is the largest Z value of the reversed
/// prefix. So each step adds `k - max(z)` new substrings.
///
/// O(n^2) overall, which for n in the low thousands is fine and is far simpler than the suffix-array route in
/// the next step. Knowing both, and which one the limit allows, is the actual skill.
pub fn distinctSubstrings(s: []const u8, scratch: []u8, z: []usize) u64 {
    std.debug.assert(scratch.len >= s.len and z.len >= s.len);
    var total: u64 = 0;
    for (1..s.len + 1) |k| {
        // The reverse of s[0..k].
        for (0..k) |i| scratch[i] = s[k - 1 - i];
        zFunction(scratch[0..k], z);

        var most: usize = 0;
        for (1..k) |i| most = @max(most, z[i]);
        total += k - most;
    }
    return total;
}
// #endregion distinct

const testing = std.testing;

// #region worked
test "the Z function on a worked example" {
    // a a b a a b a a a
    // 9 1 0 5 1 0 2 2 1
    //
    // z[3] is 5: from position 3 the string reads "aabaa", matching the first five characters, and stops
    // because s[5] is 'b' where s[8] is 'a'. The window becomes [3, 8), and z[4] is then read off z[1] rather
    // than compared - which is the whole saving.
    //
    // I first wrote 4 here, by eye. The string agrees for five, and the test is what said so.
    var z: [16]usize = undefined;
    zFunction("aabaabaaa", &z);
    try testing.expectEqualSlices(usize, &[_]usize{ 9, 1, 0, 5, 1, 0, 2, 2, 1 }, z[0..9]);
}
// #endregion worked

test "one repeated letter, and no repetition at all" {
    var z: [8]usize = undefined;
    zFunction("aaaa", &z);
    try testing.expectEqualSlices(usize, &[_]usize{ 4, 3, 2, 1 }, z[0..4]);
    zFunction("abcd", &z);
    try testing.expectEqualSlices(usize, &[_]usize{ 4, 0, 0, 0 }, z[0..4]);
}

test "finding a pattern" {
    var joined: [64]u8 = undefined;
    var z: [64]usize = undefined;
    var out: [32]usize = undefined;

    try testing.expectEqual(@as(usize, 3), findAll("aaaa", "aa", &joined, &z, &out));
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 1, 2 }, out[0..3]);
    try testing.expectEqual(@as(usize, 0), findAll("abcdef", "xyz", &joined, &z, &out));
}

test "distinct substrings, counted by hand" {
    var scratch: [16]u8 = undefined;
    var z: [16]usize = undefined;
    // "abc": a, b, c, ab, bc, abc = 6
    try testing.expectEqual(@as(u64, 6), distinctSubstrings("abc", &scratch, &z));
    // "aaa": a, aa, aaa = 3
    try testing.expectEqual(@as(u64, 3), distinctSubstrings("aaa", &scratch, &z));
    // "aba": a, b, ab, ba, aba = 5
    try testing.expectEqual(@as(u64, 5), distinctSubstrings("aba", &scratch, &z));
}

// #region cross
test "the Z function agrees with comparing each suffix against the start directly" {
    var rng = std.Random.DefaultPrng.init(5665);
    const r = rng.random();
    var s: [60]u8 = undefined;
    var z: [60]usize = undefined;

    for (0..1000) |_| {
        const n = r.intRangeAtMost(usize, 1, 60);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
        zFunction(s[0..n], &z);

        for (0..n) |i| {
            var want: usize = 0;
            while (i + want < n and s[want] == s[i + want]) want += 1;
            try testing.expectEqual(want, z[i]);
        }
    }
}

test "both ways of finding a pattern agree with each other and with the scan" {
    var rng = std.Random.DefaultPrng.init(7117);
    const r = rng.random();
    var text: [200]u8 = undefined;
    var pattern: [8]u8 = undefined;
    var joined: [256]u8 = undefined;
    var z: [256]usize = undefined;
    var out: [256]usize = undefined;

    for (0..600) |_| {
        for (&text) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');
        const plen = r.intRangeAtMost(usize, 1, 8);
        for (pattern[0..plen]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');

        const count = findAll(&text, pattern[0..plen], &joined, &z, &out);

        var want: [256]usize = undefined;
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

test "distinct substrings agrees with collecting them all in a set" {
    var rng = std.Random.DefaultPrng.init(9229);
    const r = rng.random();
    var s: [24]u8 = undefined;
    var scratch: [24]u8 = undefined;
    var z: [24]usize = undefined;

    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();

    for (0..200) |_| {
        _ = arena.reset(.retain_capacity);
        const gpa = arena.allocator();
        const n = r.intRangeAtMost(usize, 1, 24);
        for (s[0..n]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');

        var set = std.StringHashMap(void).init(gpa);
        for (0..n) |i| {
            for (i + 1..n + 1) |j| {
                try set.put(s[i..j], {});
            }
        }

        try testing.expectEqual(@as(u64, set.count()), distinctSubstrings(s[0..n], &scratch, &z));
    }
}
// #endregion cross
