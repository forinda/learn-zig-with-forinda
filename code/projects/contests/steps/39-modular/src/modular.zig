//! Arithmetic under a modulus, without overflowing.
//!
//! The answer to a counting problem is often astronomically large, so problems ask for it modulo something -
//! almost always a prime, and almost always 10^9 + 7 or 998244353. That is not a complication added to the
//! problem; it is what makes the problem answerable.
//!
//! Three things go wrong, and all three are about the *intermediate* values rather than the answer:
//!
//! 1. A product of two values below 10^9 is below 10^18, which fits a u64 - but only just, and a product of two
//!    values below 2^63 does not fit at all. Multiplication is where the overflow lives.
//! 2. Raising to a power by multiplying in a loop takes as many steps as the exponent, which at 10^18 is not a
//!    loop anybody finishes.
//! 3. There is no division. `a / b mod m` is `a * inverse(b) mod m`, and the inverse exists only when b and m
//!    share no factor.

const std = @import("std");
const extended = @import("gcd.zig").extended;

// #region basics
/// Add, subtract and multiply under `m`, with every intermediate value kept in range.
///
/// `add` does not compute `a + b` and reduce: for m near 2^64 that sum overflows first. Subtracting the modulus
/// when it would is the same answer with no intermediate above m.
pub fn add(a: u64, b: u64, m: u64) u64 {
    const s = a % m;
    const t = b % m;
    return if (s >= m - t) s - (m - t) else s + t;
}

pub fn sub(a: u64, b: u64, m: u64) u64 {
    const s = a % m;
    const t = b % m;
    return if (s >= t) s - t else s + (m - t);
}

/// Multiply under `m`, widening to 128 bits so no product can overflow.
///
/// The alternative - checking whether `a * b` fits first - is slower and gets the answer wrong whenever it does
/// not. A u128 is free on a 64-bit machine for this purpose.
pub fn mul(a: u64, b: u64, m: u64) u64 {
    const wide = @as(u128, a % m) * @as(u128, b % m);
    return @intCast(wide % m);
}
// #endregion basics

// #region power
/// `base` to the `exponent`, under `m`, in about log2(exponent) multiplications.
///
/// Square the base and halve the exponent; multiply the answer in whenever the exponent is odd. At an exponent
/// of 10^18 that is 60 multiplications rather than 10^18 of them.
pub fn power(base: u64, exponent: u64, m: u64) u64 {
    if (m == 1) return 0;
    var result: u64 = 1;
    var b = base % m;
    var e = exponent;
    while (e > 0) {
        if (e & 1 == 1) result = mul(result, b, m);
        b = mul(b, b, m);
        e >>= 1;
    }
    return result;
}
// #endregion power

// #region inverse
/// The inverse of `a` under `m`: the value `x` with `a*x = 1 (mod m)`, or null when there is none.
///
/// It exists exactly when gcd(a, m) = 1, and the extended algorithm from step 38 both decides that and produces
/// it: from `a*x + m*y = 1`, reading modulo m gives `a*x = 1`.
pub fn inverse(a: u64, m: u64) ?u64 {
    const e = extended(@intCast(a % m), @intCast(m));
    if (e.g != 1) return null;
    return @intCast(@mod(e.x, @as(i64, @intCast(m))));
}

/// The inverse when `m` is prime, by Fermat's little theorem: `a^(m-1) = 1`, so `a^(m-2)` is the inverse.
///
/// Shorter to write and needs no extended gcd, but it is **only valid for a prime modulus** and returns a
/// confidently wrong number otherwise. The tests below check it against the general version, including on a
/// composite modulus where it must not be trusted.
pub fn inversePrime(a: u64, m: u64) u64 {
    return power(a, m - 2, m);
}

/// Divide under a prime modulus.
pub fn divide(a: u64, b: u64, m: u64) ?u64 {
    const inv = inverse(b, m) orelse return null;
    return mul(a, inv, m);
}
// #endregion inverse

const testing = std.testing;

pub const big: u64 = 1_000_000_007;

test "the basics, on small numbers that can be checked by hand" {
    try testing.expectEqual(@as(u64, 3), add(10, 8, 15));
    try testing.expectEqual(@as(u64, 2), sub(10, 8, 15));
    try testing.expectEqual(@as(u64, 13), sub(8, 10, 15)); // 8 - 10 is -2, which is 13 mod 15
    try testing.expectEqual(@as(u64, 5), mul(10, 8, 15));
}

// #region nooverflow
test "add and mul hold up near the top of a u64, where the naive versions do not" {
    const m: u64 = 18_446_744_073_709_551_557; // the largest prime below 2^64
    const a = m - 1;
    const b = m - 2;

    // a + b overflows; the answer does not.
    try testing.expect(@addWithOverflow(a, b)[1] == 1);
    try testing.expectEqual(@as(u64, m - 3), add(a, b, m));

    // a * b overflows by a very long way; the answer is 2.
    try testing.expect(@mulWithOverflow(a, b)[1] == 1);
    try testing.expectEqual(@as(u64, 2), mul(a, b, m)); // (-1) * (-2) = 2
}
// #endregion nooverflow

test "powers, including the awkward exponents" {
    try testing.expectEqual(@as(u64, 1), power(5, 0, big));
    try testing.expectEqual(@as(u64, 5), power(5, 1, big));
    try testing.expectEqual(@as(u64, 1024), power(2, 10, big));
    try testing.expectEqual(@as(u64, 0), power(5, 3, 1)); // everything is 0 mod 1
    try testing.expectEqual(@as(u64, 0), power(0, 5, big));
    try testing.expectEqual(@as(u64, 1), power(0, 0, big)); // by the loop's definition
}

// #region cross
test "power agrees with multiplying in a loop" {
    var rng = std.Random.DefaultPrng.init(951);
    const r = rng.random();
    for (0..3000) |_| {
        const m = r.intRangeAtMost(u64, 2, 10_000);
        const base = r.intRangeAtMost(u64, 0, 20_000);
        const e = r.intRangeAtMost(u64, 0, 300);

        var want: u64 = 1 % m;
        for (0..e) |_| want = want * (base % m) % m;
        try testing.expectEqual(want, power(base, e, m));
    }
}

test "an inverse really inverts, and is reported as missing exactly when the gcd is not 1" {
    const g = @import("gcd.zig");
    var m: u64 = 2;
    while (m <= 60) : (m += 1) {
        var a: u64 = 0;
        while (a < m) : (a += 1) {
            const inv = inverse(a, m);
            if (g.gcd(a, m) == 1) {
                try testing.expect(inv != null);
                try testing.expectEqual(@as(u64, 1 % m), mul(a, inv.?, m));
            } else {
                try testing.expectEqual(@as(?u64, null), inv);
                // And confirm by search that no inverse exists.
                var x: u64 = 0;
                while (x < m) : (x += 1) {
                    try testing.expect(mul(a, x, m) != 1 % m);
                }
            }
        }
    }
}

test "Fermat's version matches the general one for a prime modulus, and must not be used otherwise" {
    const primes = [_]u64{ 2, 3, 5, 7, 11, 13, 101, 1009, big };
    for (primes) |m| {
        var a: u64 = 1;
        while (a < @min(m, 200)) : (a += 1) {
            try testing.expectEqual(inverse(a, m).?, inversePrime(a, m));
        }
    }

    // On a composite modulus Fermat's version returns a number that is not an inverse. 4 has no inverse mod 10,
    // and the formula gives something anyway - which is the whole hazard.
    const wrong = inversePrime(4, 10);
    try testing.expectEqual(@as(?u64, null), inverse(4, 10));
    try testing.expect(mul(4, wrong, 10) != 1);
}
// #endregion cross

test "division is multiplication by an inverse, and fails when there is none" {
    // 6 / 3 = 2 mod 7
    try testing.expectEqual(@as(?u64, 2), divide(6, 3, 7));
    // 1 / 2 mod 7 is 4, since 2 * 4 = 8 = 1
    try testing.expectEqual(@as(?u64, 4), divide(1, 2, 7));
    // No inverse of 2 mod 4
    try testing.expectEqual(@as(?u64, null), divide(1, 2, 4));
}
