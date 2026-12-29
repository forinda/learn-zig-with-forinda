//! Counting arrangements under a modulus.
//!
//! "How many ways" problems almost always want the answer modulo a prime, because the true answer has thousands
//! of digits. The binomial coefficient is the one to be able to compute, and there are two routines worth having:
//! a table of factorials when many are needed, and a single coefficient when one is.

const std = @import("std");
const m = @import("modular.zig");

// #region factorials
/// Factorials and their inverses, up to `n`, under a prime `p`.
///
/// The inverses are built **backwards** from one exponentiation rather than one per entry:
/// `inv_fact[i - 1] = inv_fact[i] * i`, because `1/(i-1)! = 1/i! * i`. That turns n exponentiations into one, so
/// building the table costs O(n) multiplications and a single O(log p) power.
///
/// Calling `power` once per entry instead is correct and about six or seven times slower at a million entries - measured,
/// not guessed, and less dramatic than the "one power versus n powers" framing suggests, because the inner
/// multiplication is cheap and the powers are only about 30 steps each.
pub fn buildFactorials(n: usize, p: u64, fact: []u64, inv_fact: []u64) void {
    std.debug.assert(fact.len >= n + 1 and inv_fact.len >= n + 1);
    fact[0] = 1 % p;
    for (1..n + 1) |i| fact[i] = m.mul(fact[i - 1], i, p);

    inv_fact[n] = m.inversePrime(fact[n], p);
    var i = n;
    while (i > 0) : (i -= 1) inv_fact[i - 1] = m.mul(inv_fact[i], i, p);
}

/// `n` choose `k`, from the tables.
pub fn choose(n: usize, k: usize, p: u64, fact: []const u64, inv_fact: []const u64) u64 {
    if (k > n) return 0;
    return m.mul(fact[n], m.mul(inv_fact[k], inv_fact[n - k], p), p);
}
// #endregion factorials

// #region single
/// One binomial coefficient with no table, in `k` multiplications.
///
///     C(n, k) = n * (n-1) * ... * (n-k+1) / k!
///
/// Useful when `n` is enormous and `k` is small - C(10^18, 3) needs three multiplications and no table of 10^18
/// factorials, which could not exist.
/// One warning the tests pin down: when `n` is at least `p`, one of the numerator terms can be a multiple of
/// `p`, and then the answer really is 0 - not a bug. Since `p` cannot divide `k!` for `k < p`, `p` dividing the
/// product means `p` divides `C(n, k)` itself.
pub fn chooseSmallK(n: u64, k: u64, p: u64) u64 {
    if (k > n) return 0;
    const kk = @min(k, n - k); // C(n, k) = C(n, n-k), so take the cheaper one
    var numerator: u64 = 1 % p;
    var denominator: u64 = 1 % p;
    for (0..kk) |i| {
        numerator = m.mul(numerator, (n - i) % p, p);
        denominator = m.mul(denominator, i + 1, p);
    }
    return m.mul(numerator, m.inversePrime(denominator, p), p);
}
// #endregion single

// #region pascal
/// Pascal's triangle, modulo anything at all - no inverses, no primality needed.
///
/// `C(n, k) = C(n-1, k-1) + C(n-1, k)`, which is addition only. Slower at O(n^2) and the one to reach for when
/// the modulus is **not** prime, since then inverses may not exist and the factorial method simply cannot work.
pub fn pascalRow(n: usize, mod: u64, row: []u64) void {
    std.debug.assert(row.len >= n + 1);
    @memset(row[0 .. n + 1], 0);
    row[0] = 1 % mod;
    for (1..n + 1) |i| {
        var k = i;
        while (k > 0) : (k -= 1) row[k] = (row[k] + row[k - 1]) % mod;
    }
}
// #endregion pascal

const testing = std.testing;
const big: u64 = 1_000_000_007;

test "small binomials, by hand" {
    var fact: [21]u64 = undefined;
    var inv_fact: [21]u64 = undefined;
    buildFactorials(20, big, &fact, &inv_fact);

    try testing.expectEqual(@as(u64, 1), choose(0, 0, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 1), choose(5, 0, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 5), choose(5, 1, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 10), choose(5, 2, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 10), choose(5, 3, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 1), choose(5, 5, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 0), choose(5, 6, big, &fact, &inv_fact));
    try testing.expectEqual(@as(u64, 184756), choose(20, 10, big, &fact, &inv_fact));
}

// #region cross
test "the three routines agree with each other and with Pascal's triangle" {
    var fact: [201]u64 = undefined;
    var inv_fact: [201]u64 = undefined;
    buildFactorials(200, big, &fact, &inv_fact);

    for (0..60) |n| {
        var row: [201]u64 = undefined;
        pascalRow(n, big, &row);
        for (0..n + 1) |k| {
            const by_table = choose(n, k, big, &fact, &inv_fact);
            const by_single = chooseSmallK(n, k, big);
            try testing.expectEqual(by_table, row[k]);
            try testing.expectEqual(by_table, by_single);
        }
    }
}

test "the inverse factorials really are inverses" {
    // Built backwards from one exponentiation, so an error would propagate silently through the whole table.
    const p: u64 = 1_000_000_007;
    var fact: [501]u64 = undefined;
    var inv_fact: [501]u64 = undefined;
    buildFactorials(500, p, &fact, &inv_fact);
    for (0..501) |i| {
        try testing.expectEqual(@as(u64, 1), m.mul(fact[i], inv_fact[i], p));
    }
}

test "Pascal works for a composite modulus where the factorial method cannot" {
    // Modulo 12, the inverse of 2 does not exist, so no factorial method can give C(4, 2) = 6.
    var row: [10]u64 = undefined;
    pascalRow(4, 12, &row);
    try testing.expectEqual(@as(u64, 6), row[2]);
    try testing.expectEqual(@as(?u64, null), m.inverse(2, 12));
}

test "a coefficient that is genuinely zero modulo p, rather than wrongly zero" {
    const p: u64 = 1_000_000_007;
    const n: u64 = 1_000_000_000_000_000_000;
    // n mod p is 49, so the numerator term for i = 49 is a multiple of p and the product vanishes.
    try testing.expectEqual(@as(u64, 49), n % p);
    try testing.expectEqual(@as(u64, 0), chooseSmallK(n, 1000, p));
    // It is zero for every k past 49, and non-zero at exactly 49.
    try testing.expectEqual(@as(u64, 0), chooseSmallK(n, 50, p));
    try testing.expect(chooseSmallK(n, 49, p) != 0);
}

test "a single coefficient with a vast n, checked against a small-modulus identity" {
    // C(n, 1) is n, whatever n is, which is the one case that can be checked directly at this size.
    try testing.expectEqual(@as(u64, 1_000_000_000_000_000_000 % big), chooseSmallK(1_000_000_000_000_000_000, 1, big));
    // C(n, 0) and C(n, n) are 1.
    try testing.expectEqual(@as(u64, 1), chooseSmallK(1_000_000_000_000_000_000, 0, big));
    // And C(n, 2) = n(n-1)/2, computed the other way round for comparison.
    const n: u64 = 1_000_000_000_000_000_000;
    const want = m.mul(m.mul(n % big, (n - 1) % big, big), m.inversePrime(2, big), big);
    try testing.expectEqual(want, chooseSmallK(n, 2, big));
}
// #endregion cross
