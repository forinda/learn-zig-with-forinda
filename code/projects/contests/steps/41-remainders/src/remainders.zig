//! The Chinese remainder theorem: rebuilding a number from what it leaves behind.
//!
//! Given that `x` leaves remainder `r1` modulo `m1`, and `r2` modulo `m2`, find `x`.
//!
//! Two reasons this is worth a step. The obvious one is that problems ask it directly. The better one is that it
//! lets a calculation that would overflow one modulus be done under several small ones and reassembled - which
//! is the same idea as working in base 10 digit by digit, with the digits being remainders.

const std = @import("std");
const g = @import("gcd.zig");
const m = @import("modular.zig");

// #region pair
/// Combine two congruences into one, or report that they contradict each other.
///
/// There is a solution exactly when `gcd(m1, m2)` divides `r2 - r1`, and then it is unique modulo
/// `lcm(m1, m2)`. When the moduli share no factor that condition is free, which is why the usual statement
/// assumes coprime moduli - but the general case is barely more code and the contradiction is a real answer.
///
/// The derivation: write `x = r1 + m1*t`. Then `r1 + m1*t = r2 (mod m2)`, so `m1*t = r2 - r1 (mod m2)`, which is
/// a linear congruence the extended gcd solves.
pub fn combine(r1: i64, m1: i64, r2: i64, m2: i64) ?struct { r: i64, m: i64 } {
    const e = g.extended(m1, m2);
    const diff = r2 - r1;
    if (@mod(diff, e.g) != 0) return null; // the two cannot both hold

    const lcm = @divExact(m1, e.g) * m2;
    // t = (diff / g) * x mod (m2 / g), then x = r1 + m1 * t.
    const step = @divExact(m2, e.g);
    const t = @mod(@mod(@divExact(diff, e.g), step) * @mod(e.x, step), step);
    const r = @mod(r1 + m1 * t, lcm);
    return .{ .r = r, .m = lcm };
}

/// Combine a whole list, left to right.
pub fn combineAll(remainders: []const i64, moduli: []const i64) ?struct { r: i64, m: i64 } {
    if (remainders.len == 0) return .{ .r = 0, .m = 1 };
    var r = @mod(remainders[0], moduli[0]);
    var mm = moduli[0];
    for (remainders[1..], moduli[1..]) |ri, mi| {
        const next = combine(r, mm, ri, mi) orelse return null;
        r = next.r;
        mm = next.m;
    }
    return .{ .r = r, .m = mm };
}
// #endregion pair

const testing = std.testing;

// #region worked
test "the classical example" {
    // x = 2 mod 3, x = 3 mod 5, x = 2 mod 7. The answer is 23, modulo 105.
    const got = combineAll(&[_]i64{ 2, 3, 2 }, &[_]i64{ 3, 5, 7 }).?;
    try testing.expectEqual(@as(i64, 23), got.r);
    try testing.expectEqual(@as(i64, 105), got.m);
}
// #endregion worked

test "two congruences that contradict each other" {
    // x = 1 mod 2 and x = 2 mod 4: the first says odd, the second says even.
    try testing.expect(combine(1, 2, 2, 4) == null);
    // But x = 1 mod 2 and x = 3 mod 4 agree, since 3 is odd.
    const ok = combine(1, 2, 3, 4).?;
    try testing.expectEqual(@as(i64, 3), ok.r);
    try testing.expectEqual(@as(i64, 4), ok.m);
}

test "a single congruence, and a modulus of 1" {
    const one = combineAll(&[_]i64{5}, &[_]i64{7}).?;
    try testing.expectEqual(@as(i64, 5), one.r);
    const trivial = combineAll(&[_]i64{0}, &[_]i64{1}).?;
    try testing.expectEqual(@as(i64, 0), trivial.r);
}

// #region cross
test "the answer really satisfies every congruence, and is the smallest that does" {
    var rng = std.Random.DefaultPrng.init(3141);
    const r = rng.random();

    for (0..4000) |_| {
        var moduli: [4]i64 = undefined;
        var remainders: [4]i64 = undefined;
        const k = r.intRangeAtMost(usize, 1, 4);
        for (0..k) |i| {
            moduli[i] = r.intRangeAtMost(i64, 1, 20);
            remainders[i] = r.intRangeAtMost(i64, 0, moduli[i] - 1);
        }

        const got = combineAll(remainders[0..k], moduli[0..k]);

        // Find the answer by searching, over a range large enough to hold the lcm.
        var product: i64 = 1;
        for (moduli[0..k]) |mi| product = g.lcmSigned(product, mi);

        var first: ?i64 = null;
        var x: i64 = 0;
        while (x < product) : (x += 1) {
            var all = true;
            for (0..k) |i| {
                if (@mod(x, moduli[i]) != remainders[i]) all = false;
            }
            if (all) {
                first = x;
                break;
            }
        }

        if (first) |want| {
            try testing.expect(got != null);
            try testing.expectEqual(want, got.?.r);
            try testing.expectEqual(product, got.?.m);
        } else {
            try testing.expect(got == null);
        }
    }
}

test "rebuilding a number from its remainders under several small moduli" {
    // The practical use: a value too large for one small modulus, carried as several remainders.
    // Moduli 97, 98, 99, 101 multiply to just over 93 million, so any value below that is recoverable.
    const moduli = [_]i64{ 97, 98, 99, 101 };
    var product: i64 = 1;
    for (moduli) |mi| product *= mi;

    var rng = std.Random.DefaultPrng.init(2718);
    const r = rng.random();
    for (0..2000) |_| {
        const carried = r.intRangeAtMost(i64, 0, product - 1);
        var remainders: [4]i64 = undefined;
        for (moduli, 0..) |mi, i| remainders[i] = @mod(carried, mi);

        const got = combineAll(&remainders, &moduli).?;
        try testing.expectEqual(carried, got.r);
        try testing.expectEqual(product, got.m);
    }
}
// #endregion cross
