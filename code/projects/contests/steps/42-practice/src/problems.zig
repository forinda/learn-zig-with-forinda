//! Reference solutions for the practice problems of stage 7.
//!
//! Every one of these is a short function whose difficulty is entirely in not overflowing and in knowing which
//! tool applies. None of them is more than a dozen lines once the right tool is picked.

const std = @import("std");
const m = @import("modular.zig");
const g = @import("gcd.zig");
const counting = @import("counting.zig");
const sieve = @import("sieve.zig");
const remainders = @import("remainders.zig");

pub const p: u64 = 1_000_000_007;

// #region divisors
/// Problem 1. How many divisors does `x` have, and what do they add up to?
///
/// Both follow from the factorisation rather than from any searching. If `x = p1^a1 * p2^a2 * ...` then every
/// divisor picks a power of each prime independently, so there are `(a1 + 1) * (a2 + 1) * ...` of them, and
/// they sum to the product of `(1 + p + p^2 + ... + p^a)` over the primes.
pub fn divisorCountAndSum(x: u64) struct { count: u64, sum: u64 } {
    var pairs: [64][2]u64 = undefined;
    const n = sieve.trialDivide(x, &pairs);
    var count: u64 = 1;
    var sum: u64 = 1;
    for (pairs[0..n]) |pair| {
        count *= pair[1] + 1;
        var term: u64 = 1;
        var power: u64 = 1;
        for (0..pair[1]) |_| {
            power *= pair[0];
            term += power;
        }
        sum *= term;
    }
    return .{ .count = count, .sum = sum };
}
// #endregion divisors

// #region totient
/// Problem 2. How many numbers from 1 to `x` share no factor with `x`?
///
///     phi(x) = x * product over distinct primes p of (1 - 1/p)
///
/// Written as `x / p * (p - 1)` so it stays in whole numbers, and dividing first is exact because p divides x.
/// This is step 38's lcm lesson in a different costume.
pub fn coprimeCount(x: u64) u64 {
    if (x == 0) return 0;
    var pairs: [64][2]u64 = undefined;
    const n = sieve.trialDivide(x, &pairs);
    var result = x;
    for (pairs[0..n]) |pair| result = result / pair[0] * (pair[0] - 1);
    return result;
}
// #endregion totient

/// Problem 3. `base` to the `exponent`, modulo `mod`, for exponents up to 10^18.
pub fn powerMod(base: u64, exponent: u64, mod: u64) u64 {
    return m.power(base, exponent, mod);
}

// #region arrangements
/// Problem 4. How many distinct arrangements of a multiset of letters, modulo a prime?
///
///     total! / (count of each letter)!
///
/// Which needs inverse factorials, because there is no division under a modulus.
pub fn arrangements(counts: []const usize, fact: []const u64, inv_fact: []const u64) u64 {
    var total: usize = 0;
    for (counts) |c| total += c;
    var result = fact[total];
    for (counts) |c| result = m.mul(result, inv_fact[c], p);
    return result;
}
// #endregion arrangements

// #region grid
/// Problem 5. Routes across an `r` by `c` grid, moving only right or down, modulo a prime.
///
/// Stage 6 filled a table for this. Here it is one binomial: every route is `r + c` moves of which `r` go down,
/// so the answer is C(r + c, r) - no table, and it works for r and c up to 10^18 with chooseSmallK.
pub fn gridRoutes(r: u64, c: u64, fact: []const u64, inv_fact: []const u64) u64 {
    if (r + c < fact.len) {
        return m.mul(fact[r + c], m.mul(inv_fact[r], inv_fact[c], p), p);
    }
    return counting.chooseSmallK(r + c, @min(r, c), p);
}
// #endregion grid

// #region crt
/// Problem 6. The smallest non-negative `x` leaving the given remainders, or null if there is none.
pub fn smallestWithRemainders(rs: []const i64, ms: []const i64) ?i64 {
    const got = remainders.combineAll(rs, ms) orelse return null;
    return got.r;
}
// #endregion crt

const testing = std.testing;

test "problem 1: divisor counts and sums" {
    // 12 = 2^2 * 3: divisors 1 2 3 4 6 12, six of them, adding to 28.
    const twelve = divisorCountAndSum(12);
    try testing.expectEqual(@as(u64, 6), twelve.count);
    try testing.expectEqual(@as(u64, 28), twelve.sum);
    // A prime has two divisors adding to p + 1.
    const prime = divisorCountAndSum(97);
    try testing.expectEqual(@as(u64, 2), prime.count);
    try testing.expectEqual(@as(u64, 98), prime.sum);
    // 1 has one divisor.
    const one = divisorCountAndSum(1);
    try testing.expectEqual(@as(u64, 1), one.count);
    try testing.expectEqual(@as(u64, 1), one.sum);
}

test "problem 1 agrees with counting divisors one at a time" {
    for (1..3000) |x| {
        var count: u64 = 0;
        var sum: u64 = 0;
        for (1..x + 1) |d| {
            if (x % d == 0) {
                count += 1;
                sum += d;
            }
        }
        const got = divisorCountAndSum(x);
        try testing.expectEqual(count, got.count);
        try testing.expectEqual(sum, got.sum);
    }
}

test "problem 2 agrees with counting coprimes one at a time" {
    for (1..3000) |x| {
        var count: u64 = 0;
        for (1..x + 1) |k| {
            if (g.gcd(x, k) == 1) count += 1;
        }
        try testing.expectEqual(count, coprimeCount(x));
    }
}

test "problem 3: powers at exponents a loop could not reach" {
    try testing.expectEqual(@as(u64, 1), powerMod(7, 0, p));
    // Fermat: a^(p-1) = 1 for a not divisible by p.
    try testing.expectEqual(@as(u64, 1), powerMod(7, p - 1, p));
    try testing.expectEqual(@as(u64, 7), powerMod(7, p, p));
}

test "problem 4: arrangements of a multiset" {
    var fact: [101]u64 = undefined;
    var inv_fact: [101]u64 = undefined;
    counting.buildFactorials(100, p, &fact, &inv_fact);

    // "aabb": 4!/(2!2!) = 6.
    try testing.expectEqual(@as(u64, 6), arrangements(&[_]usize{ 2, 2 }, &fact, &inv_fact));
    // "abc": 3! = 6.
    try testing.expectEqual(@as(u64, 6), arrangements(&[_]usize{ 1, 1, 1 }, &fact, &inv_fact));
    // "aaaa": one arrangement.
    try testing.expectEqual(@as(u64, 1), arrangements(&[_]usize{4}, &fact, &inv_fact));
    // "mississippi": 11!/(1! 4! 4! 2!) = 34650.
    try testing.expectEqual(@as(u64, 34650), arrangements(&[_]usize{ 1, 4, 4, 2 }, &fact, &inv_fact));
}

// #region gridtest
test "problem 5 agrees with stage 6's table on small grids" {
    var fact: [201]u64 = undefined;
    var inv_fact: [201]u64 = undefined;
    counting.buildFactorials(200, p, &fact, &inv_fact);

    for (0..20) |r| {
        for (0..20) |c| {
            // The table from stage 6, filled here as the independent answer.
            var table: [20][20]u64 = undefined;
            for (0..r + 1) |i| {
                for (0..c + 1) |j| {
                    table[i][j] = if (i == 0 or j == 0) 1 else (table[i - 1][j] + table[i][j - 1]) % p;
                }
            }
            try testing.expectEqual(table[r][c], gridRoutes(r, c, &fact, &inv_fact));
        }
    }
}
// #endregion gridtest

test "problem 6: the smallest number with given remainders" {
    try testing.expectEqual(@as(?i64, 23), smallestWithRemainders(&[_]i64{ 2, 3, 2 }, &[_]i64{ 3, 5, 7 }));
    try testing.expect(smallestWithRemainders(&[_]i64{ 1, 2 }, &[_]i64{ 2, 4 }) == null);
}

test "problem 6 agrees with searching" {
    var rng = std.Random.DefaultPrng.init(555);
    const r = rng.random();
    for (0..1500) |_| {
        var ms: [3]i64 = undefined;
        var rs: [3]i64 = undefined;
        for (0..3) |i| {
            ms[i] = r.intRangeAtMost(i64, 1, 14);
            rs[i] = r.intRangeAtMost(i64, 0, ms[i] - 1);
        }
        const got = smallestWithRemainders(&rs, &ms);

        var want: ?i64 = null;
        var x: i64 = 0;
        while (x < 14 * 14 * 14) : (x += 1) {
            if (@mod(x, ms[0]) == rs[0] and @mod(x, ms[1]) == rs[1] and @mod(x, ms[2]) == rs[2]) {
                want = x;
                break;
            }
        }
        try testing.expectEqual(want, got);
    }
}
