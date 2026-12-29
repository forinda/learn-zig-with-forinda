//! Hashing a string, and the collision risk that comes with it.
//!
//! A polynomial hash turns any substring into one number in constant time, after linear preparation. That makes
//! "are these two substrings equal?" a single comparison instead of a scan - and it is the one technique in this
//! stage that can be **wrong**.
//!
//! Everything else here is exact. This is not, and the honest way to teach it is to state the chance of a
//! collision, then measure whether the measurement agrees.

const std = @import("std");

/// A prime just under 2^61, so products fit in a u128 and the modulus is large enough that collisions are rare.
///
/// Using 2^64 itself - letting the arithmetic wrap - is the common shortcut and is **breakable**: there is a
/// known family of strings that collide under any base for a power-of-two modulus (Thue-Morse strings), so a
/// contest with anti-hash tests will find them. A prime modulus has no such family.
pub const mod: u64 = 2_305_843_009_213_693_951; // 2^61 - 1

pub const Hash = struct {
    /// prefix[i] = hash of the first i characters.
    prefix: []u64,
    /// power[i] = base^i mod `mod`.
    power: []u64,
    base: u64,

    /// Prepare the tables. `prefix` and `power` must hold at least `text.len + 1` entries.
    pub fn init(text: []const u8, base: u64, prefix: []u64, power: []u64) Hash {
        std.debug.assert(prefix.len >= text.len + 1 and power.len >= text.len + 1);
        prefix[0] = 0;
        power[0] = 1;
        for (text, 0..) |c, i| {
            prefix[i + 1] = add(mul(prefix[i], base), c);
            power[i + 1] = mul(power[i], base);
        }
        return .{ .prefix = prefix, .power = power, .base = base };
    }

    // #region substring
    /// The hash of `text[from..to]`, in constant time.
    ///
    ///     hash(s[0..to]) = hash(s[0..from]) * base^(to-from) + hash(s[from..to])
    ///
    /// so rearranging gives the line below. This is the same trick as a prefix sum, with multiplication by a
    /// power of the base standing in for the shift.
    pub fn of(self: Hash, from: usize, to: usize) u64 {
        const shifted = mul(self.prefix[from], self.power[to - from]);
        return sub(self.prefix[to], shifted);
    }
    // #endregion substring
};

fn add(a: u64, b: u64) u64 {
    const s = a + b;
    return if (s >= mod) s - mod else s;
}

fn sub(a: u64, b: u64) u64 {
    return if (a >= b) a - b else a + (mod - b);
}

fn mul(a: u64, b: u64) u64 {
    return @intCast(@as(u128, a) * @as(u128, b) % mod);
}

// #region find
/// Every position where `pattern` occurs in `text`, by hashing. Returns how many were written.
///
/// One hash comparison per position, so O(n) after preparation - but a match reported here is a match of the
/// *hashes*, and two different substrings can share one. Whether that matters is the next section's question.
pub fn findAll(text: []const u8, pattern: []const u8, prefix: []u64, power: []u64, out: []usize) usize {
    if (pattern.len == 0 or pattern.len > text.len) return 0;
    const h = Hash.init(text, 131, prefix, power);

    // The pattern's own hash, computed directly rather than with a second table.
    var want: u64 = 0;
    for (pattern) |c| want = add(mul(want, 131), c);

    var count: usize = 0;
    for (0..text.len - pattern.len + 1) |i| {
        if (h.of(i, i + pattern.len) == want) {
            out[count] = i;
            count += 1;
        }
    }
    return count;
}
// #endregion find

const testing = std.testing;

test "a substring's hash matches the hash of that substring computed directly" {
    const text = "the quick brown fox jumps over the lazy dog";
    var prefix: [64]u64 = undefined;
    var power: [64]u64 = undefined;
    const h = Hash.init(text, 131, &prefix, &power);

    // Every substring, checked against hashing it from scratch.
    for (0..text.len + 1) |from| {
        for (from..text.len + 1) |to| {
            var want: u64 = 0;
            for (text[from..to]) |c| want = add(mul(want, 131), c);
            try testing.expectEqual(want, h.of(from, to));
        }
    }
}

// #region equaltest
test "equal substrings hash equally, wherever they are" {
    const text = "abcabcabc";
    var prefix: [16]u64 = undefined;
    var power: [16]u64 = undefined;
    const h = Hash.init(text, 131, &prefix, &power);

    try testing.expectEqual(h.of(0, 3), h.of(3, 6));
    try testing.expectEqual(h.of(0, 3), h.of(6, 9));
    try testing.expectEqual(h.of(0, 6), h.of(3, 9));
    // And an empty substring hashes to 0, wherever it is taken.
    try testing.expectEqual(h.of(4, 4), h.of(7, 7));
}
// #endregion equaltest

test "findAll finds every occurrence, including overlapping ones" {
    const text = "aaaa";
    var prefix: [16]u64 = undefined;
    var power: [16]u64 = undefined;
    var out: [16]usize = undefined;

    const count = findAll(text, "aa", &prefix, &power, &out);
    try testing.expectEqual(@as(usize, 3), count);
    try testing.expectEqualSlices(usize, &[_]usize{ 0, 1, 2 }, out[0..3]);
}

// #region cross
test "findAll agrees with the obvious scan on random text, with no false negatives" {
    var rng = std.Random.DefaultPrng.init(808);
    const r = rng.random();

    var text: [200]u8 = undefined;
    var pattern: [8]u8 = undefined;
    var prefix: [256]u64 = undefined;
    var power: [256]u64 = undefined;
    var out: [256]usize = undefined;

    for (0..600) |_| {
        // A small alphabet, so matches actually happen.
        for (&text) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');
        const plen = r.intRangeAtMost(usize, 1, 8);
        for (pattern[0..plen]) |*c| c.* = r.intRangeAtMost(u8, 'a', 'c');

        const count = findAll(&text, pattern[0..plen], &prefix, &power, &out);

        // The obvious answer.
        var want: [256]usize = undefined;
        var wanted: usize = 0;
        for (0..text.len - plen + 1) |i| {
            if (std.mem.eql(u8, text[i .. i + plen], pattern[0..plen])) {
                want[wanted] = i;
                wanted += 1;
            }
        }

        // The hash can in principle report a position that is not a match. It cannot miss one: equal strings
        // always hash equally. So the found set must contain the true set, and the test checks both directions
        // separately, because they are different claims with different likelihoods.
        try testing.expectEqual(wanted, count);
        try testing.expectEqualSlices(usize, want[0..wanted], out[0..count]);
    }
}
// #endregion cross
