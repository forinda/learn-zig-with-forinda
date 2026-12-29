//! Reference solutions for the practice problems of stage 6.
//!
//! One problem per family, plus one that belongs to two. For each, the exercise is the same: write the
//! recurrence down first, say what the table costs, and only then write the loop.

const std = @import("std");

// #region coins
/// Problem 1 (knapsack family). The fewest coins making `amount`, with unlimited coins of each value.
///
///     fewest(0) = 0
///     fewest(a) = 1 + min over coins c <= a of fewest(a - c)
///
/// The sweep goes **upwards**, because a coin may be used more than once - the opposite of step 31's bag, and
/// the same one-line difference.
pub fn fewestCoins(coins: []const u32, amount: u32, table: []u32) ?u32 {
    const none = std.math.maxInt(u32);
    std.debug.assert(table.len >= amount + 1);
    const row = table[0 .. amount + 1];
    @memset(row, none);
    row[0] = 0;

    for (1..amount + 1) |a| {
        for (coins) |c| {
            if (c > a or row[a - c] == none) continue;
            row[a] = @min(row[a], row[a - c] + 1);
        }
    }
    return if (row[amount] == none) null else row[amount];
}
// #endregion coins

// #region stairs
/// Problem 2 (grid family, in one dimension). How many ways to climb `n` stairs taking 1, 2 or 3 at a time,
/// counted modulo `m`.
///
///     ways(0) = 1
///     ways(n) = ways(n - 1) + ways(n - 2) + ways(n - 3)
///
/// Three numbers, not a table: the recurrence reaches back three places, so three places is all it needs. The
/// modulus is here because the count passes 2^64 at about n = 90, which step 33 ran into with grid routes.
pub fn climbWays(n: u64, m: u64) u64 {
    var a: u64 = 1; // ways(0)
    var b: u64 = 0;
    var c: u64 = 0;
    var i: u64 = 0;
    while (i < n) : (i += 1) {
        const next = (a + b + c) % m;
        c = b;
        b = a;
        a = next;
    }
    return a % m;
}
// #endregion stairs

// #region common
/// Problem 3 (grid family, two strings). The longest subsequence common to both strings.
///
///     common(i, j) = 0                                           either string exhausted
///     common(i, j) = 1 + common(i + 1, j + 1)                     when a[i] == b[j]
///     common(i, j) = max(common(i + 1, j), common(i, j + 1))      otherwise
///
/// Two rows, not a table, for the same reason step 33's grid needed one: each cell reads only the row after it.
pub fn longestCommon(a: []const u8, b: []const u8, prev: []u32, curr: []u32) u32 {
    std.debug.assert(prev.len >= b.len + 1 and curr.len >= b.len + 1);
    @memset(prev[0 .. b.len + 1], 0);

    var i = a.len;
    while (i > 0) {
        i -= 1;
        curr[b.len] = 0;
        var j = b.len;
        while (j > 0) {
            j -= 1;
            curr[j] = if (a[i] == b[j]) prev[j + 1] + 1 else @max(prev[j], curr[j + 1]);
        }
        @memcpy(prev[0 .. b.len + 1], curr[0 .. b.len + 1]);
    }
    return prev[0];
}
// #endregion common

// #region palindrome
/// Problem 4 (interval family). The fewest letters to insert to make a string read the same both ways.
///
///     inserts(lo, hi) = 0                                             a range of 0 or 1 letters
///     inserts(lo, hi) = inserts(lo + 1, hi - 1)                       when the ends match
///     inserts(lo, hi) = 1 + min(inserts(lo + 1, hi), inserts(lo, hi - 1))   otherwise
///
/// Filled by increasing length, like step 34, because a range is answered in terms of shorter ones.
pub fn fewestInserts(s: []const u8, table: []u32) u32 {
    const n = s.len;
    if (n < 2) return 0;
    std.debug.assert(table.len >= n * n);

    for (0..n) |i| table[i * n + i] = 0;

    var length: usize = 2;
    while (length <= n) : (length += 1) {
        var lo: usize = 0;
        while (lo + length <= n) : (lo += 1) {
            const hi = lo + length - 1;
            table[lo * n + hi] = if (s[lo] == s[hi])
                (if (length == 2) 0 else table[(lo + 1) * n + (hi - 1)])
            else
                1 + @min(table[(lo + 1) * n + hi], table[lo * n + (hi - 1)]);
        }
    }
    return table[0 * n + (n - 1)];
}
// #endregion palindrome

// #region split
/// Problem 5 (subset family). Can a list be split into two parts of equal total?
///
/// The state is which totals are reachable, and a `u64` per 64 totals makes the whole row of reachable sums one
/// shift-and-or per item. The recurrence is the knapsack's, and the bitset is a loop detail.
pub fn canSplitEvenly(values: []const u32, bits: []u64) bool {
    var total: u32 = 0;
    for (values) |v| total += v;
    if (total % 2 == 1) return false;
    const half = total / 2;
    std.debug.assert(bits.len >= half / 64 + 1);

    @memset(bits, 0);
    bits[0] = 1; // a total of 0 is reachable

    for (values) |v| shiftOr(bits, v, half);
    return bits[half / 64] & (@as(u64, 1) << @intCast(half % 64)) != 0;
}

/// `bits |= bits << by`, over the whole array, keeping everything up to `limit`.
fn shiftOr(bits: []u64, by: u32, limit: u32) void {
    const words = limit / 64 + 1;
    const word_shift = by / 64;
    const bit_shift: u6 = @intCast(by % 64);

    var i = words;
    while (i > word_shift) {
        i -= 1;
        const from = i - word_shift;
        var piece = bits[from] << bit_shift;
        if (bit_shift > 0 and from > 0) piece |= bits[from - 1] >> @intCast(64 - @as(u32, bit_shift));
        bits[i] |= piece;
    }
}
// #endregion split

// #region digitsum
/// Problem 6 (digit family). How many numbers from 0 to `limit` have digits adding to `want`.
///
/// The state is the position, the total so far, and whether the prefix is still capped. No `started` flag is
/// needed here, because a leading zero adds nothing to the sum and so changes no answer - which is worth
/// checking rather than assuming, and the tests do.
pub fn countDigitSum(limit: u64, want: u32) u64 {
    var digits: [20]u8 = undefined;
    var len: usize = 0;
    var x = limit;
    if (x == 0) {
        digits[0] = 0;
        len = 1;
    }
    while (x > 0) : (x /= 10) {
        digits[len] = @intCast(x % 10);
        len += 1;
    }
    std.mem.reverse(u8, digits[0..len]);

    var table: [21][172][2]u64 = undefined;
    var filled: [21][172][2]bool = undefined;
    for (&filled) |*a| for (a) |*b| @memset(b, false);
    if (want > 171) return 0;

    return sumWalk(digits[0..len], 0, 0, false, want, &table, &filled);
}

fn sumWalk(
    digits: []const u8,
    i: usize,
    so_far: u32,
    free: bool,
    want: u32,
    table: *[21][172][2]u64,
    filled: *[21][172][2]bool,
) u64 {
    if (so_far > want) return 0;
    if (i == digits.len) return if (so_far == want) 1 else 0;
    const f: usize = if (free) 1 else 0;
    if (filled[i][so_far][f]) return table[i][so_far][f];

    const top: u8 = if (free) 9 else digits[i];
    var total: u64 = 0;
    var d: u8 = 0;
    while (d <= top) : (d += 1) {
        total += sumWalk(digits, i + 1, so_far + d, free or d < top, want, table, filled);
    }

    filled[i][so_far][f] = true;
    table[i][so_far][f] = total;
    return total;
}
// #endregion digitsum

const testing = std.testing;

test "problem 1: fewest coins, and the amounts no coins can make" {
    var table: [12]u32 = undefined;
    const coins = [_]u32{ 1, 3, 4 };
    try testing.expectEqual(@as(?u32, 2), fewestCoins(&coins, 6, &table)); // 3 + 3, not 4 + 1 + 1
    try testing.expectEqual(@as(?u32, 0), fewestCoins(&coins, 0, table[0..1]));
    const awkward = [_]u32{ 5, 7 };
    try testing.expectEqual(@as(?u32, null), fewestCoins(&awkward, 3, table[0..4]));
}

test "problem 1 agrees with its recurrence" {
    var rng = std.Random.DefaultPrng.init(111);
    const r = rng.random();
    for (0..400) |_| {
        var coins: [4]u32 = undefined;
        const k = r.intRangeAtMost(usize, 1, 4);
        for (coins[0..k]) |*c| c.* = r.intRangeAtMost(u32, 1, 12);
        const amount = r.intRangeAtMost(u32, 0, 30);

        var table: [31]u32 = undefined;
        const got = fewestCoins(coins[0..k], amount, table[0 .. amount + 1]);
        try testing.expectEqual(coinSpec(coins[0..k], amount), got);
    }
}

/// The independent answer: fewest coins is a shortest path, where each amount is a node and each coin an edge
/// of weight 1. A queue finds it, which is stage 4's algorithm rather than a second copy of stage 6's loop.
///
/// Writing the recurrence out as a plain recursion would be the more obvious check and is unusable here: with a
/// coin of value 1 and an amount of 30 it branches to about 4^30 calls. A different algorithm is both faster and
/// a stronger check.
fn coinSpec(coins: []const u32, amount: u32) ?u32 {
    var distance: [64]u32 = @splat(std.math.maxInt(u32));
    var queue: [64]u32 = undefined;
    distance[0] = 0;
    queue[0] = 0;
    var head: usize = 0;
    var tail: usize = 1;
    while (head < tail) {
        const a = queue[head];
        head += 1;
        if (a == amount) return distance[a];
        for (coins) |c| {
            const next = a + c;
            if (next > amount or distance[next] != std.math.maxInt(u32)) continue;
            distance[next] = distance[a] + 1;
            queue[tail] = next;
            tail += 1;
        }
    }
    return null;
}

test "problem 2: climbing stairs" {
    const big = 1_000_000_007;
    try testing.expectEqual(@as(u64, 1), climbWays(0, big));
    try testing.expectEqual(@as(u64, 1), climbWays(1, big));
    try testing.expectEqual(@as(u64, 2), climbWays(2, big)); // 1+1, 2
    try testing.expectEqual(@as(u64, 4), climbWays(3, big)); // 1+1+1, 1+2, 2+1, 3
    try testing.expectEqual(@as(u64, 7), climbWays(4, big));
    try testing.expectEqual(@as(u64, 13), climbWays(5, big));
}

test "problem 3: the longest common subsequence" {
    var prev: [8]u32 = undefined;
    var curr: [8]u32 = undefined;
    // "AGGTAB" and "GXTXAYB" share "GTAB", of length 4.
    try testing.expectEqual(@as(u32, 4), longestCommon("AGGTAB", "GXTXAYB", &prev, &curr));
    try testing.expectEqual(@as(u32, 0), longestCommon("abc", "xyz", prev[0..4], curr[0..4]));
    try testing.expectEqual(@as(u32, 0), longestCommon("", "abc", prev[0..4], curr[0..4]));
}

test "problem 3 agrees with its recurrence" {
    var rng = std.Random.DefaultPrng.init(222);
    const r = rng.random();
    for (0..400) |_| {
        var a: [8]u8 = undefined;
        var b: [8]u8 = undefined;
        const an = r.intRangeAtMost(usize, 0, 8);
        const bn = r.intRangeAtMost(usize, 0, 8);
        for (a[0..an]) |*ch| ch.* = 'a' + r.uintLessThan(u8, 3);
        for (b[0..bn]) |*ch| ch.* = 'a' + r.uintLessThan(u8, 3);

        var prev: [9]u32 = undefined;
        var curr: [9]u32 = undefined;
        const got = longestCommon(a[0..an], b[0..bn], prev[0 .. bn + 1], curr[0 .. bn + 1]);
        try testing.expectEqual(commonSpec(a[0..an], b[0..bn], 0, 0), got);
    }
}

fn commonSpec(a: []const u8, b: []const u8, i: usize, j: usize) u32 {
    if (i == a.len or j == b.len) return 0;
    if (a[i] == b[j]) return 1 + commonSpec(a, b, i + 1, j + 1);
    return @max(commonSpec(a, b, i + 1, j), commonSpec(a, b, i, j + 1));
}

test "problem 4: fewest inserts to make a palindrome" {
    var table: [64]u32 = undefined;
    try testing.expectEqual(@as(u32, 0), fewestInserts("aba", table[0..9]));
    try testing.expectEqual(@as(u32, 0), fewestInserts("a", table[0..1]));
    try testing.expectEqual(@as(u32, 1), fewestInserts("ab", table[0..4]));
    // "abcd" needs three: dcb|abcd or similar.
    try testing.expectEqual(@as(u32, 3), fewestInserts("abcd", table[0..16]));
}

test "problem 4 agrees with its recurrence" {
    var rng = std.Random.DefaultPrng.init(333);
    const r = rng.random();
    for (0..400) |_| {
        var s: [8]u8 = undefined;
        const n = r.intRangeAtMost(usize, 0, 8);
        for (s[0..n]) |*ch| ch.* = 'a' + r.uintLessThan(u8, 3);

        var table: [64]u32 = undefined;
        const got = fewestInserts(s[0..n], if (n == 0) table[0..0] else table[0 .. n * n]);
        const spec = if (n < 2) 0 else insertSpec(s[0..n], 0, n - 1);
        try testing.expectEqual(spec, got);
    }
}

fn insertSpec(s: []const u8, lo: usize, hi: usize) u32 {
    if (lo >= hi) return 0;
    if (s[lo] == s[hi]) return insertSpec(s, lo + 1, hi - 1);
    return 1 + @min(insertSpec(s, lo + 1, hi), insertSpec(s, lo, hi - 1));
}

// #region splittest
test "problem 5: splitting a list into two equal halves" {
    var bits: [64]u64 = undefined;
    try testing.expect(canSplitEvenly(&[_]u32{ 1, 5, 11, 5 }, &bits)); // 1+5+5 = 11
    try testing.expect(!canSplitEvenly(&[_]u32{ 1, 2, 5 }, &bits)); // total 8, but no subset makes 4
    try testing.expect(!canSplitEvenly(&[_]u32{ 1, 2, 3, 5 }, &bits)); // total 11, odd
    try testing.expect(canSplitEvenly(&[_]u32{}, &bits)); // nothing splits into two nothings
}

test "problem 5 agrees with trying every subset" {
    var rng = std.Random.DefaultPrng.init(444);
    const r = rng.random();
    for (0..2000) |_| {
        var values: [12]u32 = undefined;
        const n = r.intRangeAtMost(usize, 0, 12);
        for (values[0..n]) |*v| v.* = r.intRangeAtMost(u32, 1, 30);

        var total: u32 = 0;
        for (values[0..n]) |v| total += v;

        var bits: [64]u64 = undefined;
        const got = canSplitEvenly(values[0..n], &bits);

        var any = false;
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << @intCast(n))) : (mask += 1) {
            var sum: u32 = 0;
            for (0..n) |i| {
                if (mask & (@as(u32, 1) << @intCast(i)) != 0) sum += values[i];
            }
            if (sum * 2 == total) any = true;
        }
        try testing.expectEqual(any, got);
    }
}
// #endregion splittest

test "problem 6: counting by digit sum" {
    // 0..99 with digits adding to 5: 5, 14, 23, 32, 41, 50 = 6.
    try testing.expectEqual(@as(u64, 6), countDigitSum(99, 5));
    try testing.expectEqual(@as(u64, 1), countDigitSum(0, 0));
    try testing.expectEqual(@as(u64, 0), countDigitSum(99, 200));
}

test "problem 6 agrees with counting one number at a time" {
    for ([_]u64{ 0, 9, 10, 99, 100, 1000, 54321 }) |limit| {
        for ([_]u32{ 0, 1, 5, 9, 10, 15, 27 }) |want| {
            var brute: u64 = 0;
            var x: u64 = 0;
            while (x <= limit) : (x += 1) {
                var sum: u32 = 0;
                var n = x;
                if (n == 0) sum = 0;
                while (n > 0) : (n /= 10) sum += @intCast(n % 10);
                if (sum == want) brute += 1;
            }
            try testing.expectEqual(brute, countDigitSum(limit, want));
        }
    }
}
