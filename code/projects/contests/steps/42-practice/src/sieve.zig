//! Primes, and factorising fast.
//!
//! Two jobs that look like one. Finding every prime up to n is a sieve. Factorising one number is trial
//! division - unless you will factorise many, in which case the sieve can be made to answer that too, and the
//! difference is large.

const std = @import("std");

// #region sieve
/// Mark the composites up to and including `n`. `is_prime[i]` is then true exactly when i is prime.
///
/// The inner loop starts at `p * p`, not `2 * p`: any smaller multiple of p has a factor below p and was
/// already marked when that factor was reached. And the outer loop stops at sqrt(n), because a composite
/// larger than that has already been marked by its smaller factor.
///
/// Both are the same observation twice, and together they are what makes this O(n log log n) rather than
/// O(n log n).
pub fn sieve(n: usize, is_prime: []bool) void {
    std.debug.assert(is_prime.len >= n + 1);
    @memset(is_prime[0 .. n + 1], true);
    if (n >= 0) is_prime[0] = false;
    if (n >= 1) is_prime[1] = false;

    var p: usize = 2;
    while (p * p <= n) : (p += 1) {
        if (!is_prime[p]) continue;
        var at = p * p;
        while (at <= n) : (at += p) is_prime[at] = false;
    }
}
// #endregion sieve

// #region smallest
/// The smallest prime factor of every number up to `n`.
///
/// This is the sieve again with one change - record the factor instead of a flag - and it turns factorising
/// into a walk: divide by `smallest[x]` and repeat. Each step at least halves the number, so a factorisation is
/// at most log2(n) divisions with no searching at all.
pub fn smallestFactors(n: usize, smallest: []u32) void {
    std.debug.assert(smallest.len >= n + 1);
    @memset(smallest[0 .. n + 1], 0);

    var p: usize = 2;
    while (p <= n) : (p += 1) {
        if (smallest[p] != 0) continue; // already has a factor, so composite
        var at = p;
        while (at <= n) : (at += p) {
            if (smallest[at] == 0) smallest[at] = @intCast(p);
        }
    }
}

/// Factorise using the table. Writes (prime, power) pairs and returns how many there are.
pub fn factorise(x: u32, smallest: []const u32, out: [][2]u32) usize {
    var n = x;
    var count: usize = 0;
    while (n > 1) {
        const p = smallest[n];
        var power: u32 = 0;
        while (n % p == 0) {
            n /= p;
            power += 1;
        }
        out[count] = .{ p, power };
        count += 1;
    }
    return count;
}
// #endregion smallest

// #region trial
/// Factorising one number with no table: divide by each candidate up to its square root.
///
/// The loop bound is the point. Once no factor below sqrt(n) remains, whatever is left is prime - so this is
/// O(sqrt(n)) and not O(n), which is the difference between instant and impossible at 10^18.
pub fn trialDivide(x: u64, out: [][2]u64) usize {
    var n = x;
    var count: usize = 0;
    var p: u64 = 2;
    while (p * p <= n) : (p += 1) {
        if (n % p != 0) continue;
        var power: u32 = 0;
        while (n % p == 0) {
            n /= p;
            power += 1;
        }
        out[count] = .{ p, power };
        count += 1;
    }
    if (n > 1) {
        out[count] = .{ n, 1 };
        count += 1;
    }
    return count;
}
// #endregion trial

const testing = std.testing;

test "the primes up to 30" {
    var is_prime: [31]bool = undefined;
    sieve(30, &is_prime);
    const want = [_]usize{ 2, 3, 5, 7, 11, 13, 17, 19, 23, 29 };
    var found: [10]usize = undefined;
    var at: usize = 0;
    for (0..31) |i| {
        if (is_prime[i]) {
            found[at] = i;
            at += 1;
        }
    }
    try testing.expectEqual(@as(usize, 10), at);
    try testing.expectEqualSlices(usize, &want, &found);
}

test "0 and 1 are not prime, and 2 is" {
    var is_prime: [3]bool = undefined;
    sieve(2, &is_prime);
    try testing.expect(!is_prime[0]);
    try testing.expect(!is_prime[1]);
    try testing.expect(is_prime[2]);
}

// #region cross
test "the sieve agrees with trial division on every number up to 20000" {
    const n = 20_000;
    var is_prime: [n + 1]bool = undefined;
    sieve(n, &is_prime);

    for (2..n + 1) |x| {
        var divisible = false;
        var d: usize = 2;
        while (d * d <= x) : (d += 1) {
            if (x % d == 0) divisible = true;
        }
        try testing.expectEqual(!divisible, is_prime[x]);
    }
}

test "the two factorisations agree, and their powers multiply back to the number" {
    const n = 5000;
    var smallest: [n + 1]u32 = undefined;
    smallestFactors(n, &smallest);

    for (2..n + 1) |x| {
        var by_table: [16][2]u32 = undefined;
        var by_trial: [16][2]u64 = undefined;
        const a = factorise(@intCast(x), &smallest, &by_table);
        const b = trialDivide(x, &by_trial);
        try testing.expectEqual(b, a);

        // Checking the factors multiply back is a different claim from the two agreeing: both could be wrong
        // in the same way, and this catches that.
        var product: u64 = 1;
        for (by_table[0..a]) |pair| {
            try testing.expectEqual(@as(u64, pair[0]), by_trial[0..b][
                blk: {
                    for (by_trial[0..b], 0..) |other, i| {
                        if (other[0] == pair[0]) break :blk i;
                    }
                    unreachable;
                }
            ][0]);
            for (0..pair[1]) |_| product *= pair[0];
        }
        try testing.expectEqual(@as(u64, x), product);
    }
}
// #endregion cross

test "a prime factorises to itself, and a power of two to one pair" {
    var smallest: [1001]u32 = undefined;
    smallestFactors(1000, &smallest);
    var out: [16][2]u32 = undefined;
    try testing.expectEqual(@as(usize, 1), factorise(997, &smallest, &out));
    try testing.expectEqual(@as(u32, 997), out[0][0]);
    try testing.expectEqual(@as(u32, 1), out[0][1]);
    try testing.expectEqual(@as(usize, 1), factorise(512, &smallest, &out));
    try testing.expectEqual(@as(u32, 2), out[0][0]);
    try testing.expectEqual(@as(u32, 9), out[0][1]);
}
