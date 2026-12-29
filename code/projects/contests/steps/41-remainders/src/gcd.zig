//! The greatest common divisor, and the extended version that is the reason it matters here.
//!
//! The plain gcd is three lines and everyone knows it. The extended version finds `x` and `y` with
//! `a*x + b*y = gcd(a, b)`, and that identity is what gives modular inverses in the next step - so this is less
//! a topic than a tool being sharpened.

const std = @import("std");

// #region euclid
/// gcd(a, b) = gcd(b, a mod b), and gcd(a, 0) = a.
///
/// Why it terminates quickly: `a mod b` is less than half of `a` whenever b <= a/2, and otherwise `a mod b` is
/// `a - b`, which is also less than a/2. So two steps at least halve the larger number, and the whole thing is
/// O(log min(a, b)) - about 90 steps at the limit of a u64, not 10^18 of them.
pub fn gcd(a: u64, b: u64) u64 {
    var x = a;
    var y = b;
    while (y != 0) {
        const t = x % y;
        x = y;
        y = t;
    }
    return x;
}

/// The least common multiple, divided before multiplied so it does not overflow on the way.
///
/// `a * b / gcd` overflows for a and b near 2^32 even when the answer fits. `a / gcd * b` cannot, because
/// `a / gcd` is exact.
pub fn lcm(a: u64, b: u64) u64 {
    if (a == 0 or b == 0) return 0;
    return a / gcd(a, b) * b;
}
// #endregion euclid

// #region extended
/// Returns gcd(a, b) and the `x`, `y` with `a*x + b*y = gcd(a, b)`.
///
/// The recursion carries the identity back up. If `b*x' + (a mod b)*y' = g`, then substituting
/// `a mod b = a - (a/b)*b` gives `a*y' + b*(x' - (a/b)*y') = g`, which is the line below.
///
/// `x` and `y` are signed and genuinely go negative: for a = 3, b = 5 the answer is `3*2 + 5*(-1) = 1`. Writing
/// them unsigned is the most common way to get this wrong, and it fails quietly because the arithmetic wraps to
/// a value that still satisfies the identity modulo 2^64.
pub fn extended(a: i64, b: i64) struct { g: i64, x: i64, y: i64 } {
    if (b == 0) return .{ .g = a, .x = 1, .y = 0 };
    const sub = extended(b, @mod(a, b));
    return .{
        .g = sub.g,
        .x = sub.y,
        .y = sub.x - @divFloor(a, b) * sub.y,
    };
}
// #endregion extended

// #region solve
/// Solve `a*x + b*y = c` in whole numbers, or report that it cannot be done.
///
/// It can be done exactly when `gcd(a, b)` divides `c` - which is the identity read backwards: every value
/// `a*x + b*y` can take is a multiple of the gcd, and the extended algorithm shows the gcd itself is reachable.
pub fn solveLinear(a: i64, b: i64, c: i64) ?struct { x: i64, y: i64 } {
    const e = extended(a, b);
    if (e.g == 0) return if (c == 0) .{ .x = 0, .y = 0 } else null;
    if (@mod(c, e.g) != 0) return null;
    const k = @divExact(c, e.g);
    return .{ .x = e.x * k, .y = e.y * k };
}
/// The least common multiple of two signed values, for the tests that need it.
pub fn lcmSigned(a: i64, b: i64) i64 {
    if (a == 0 or b == 0) return 0;
    const e = extended(a, b);
    return @divExact(a, e.g) * b;
}
// #endregion solve

const testing = std.testing;

test "gcd of the usual cases" {
    try testing.expectEqual(@as(u64, 6), gcd(48, 18));
    try testing.expectEqual(@as(u64, 1), gcd(17, 5));
    try testing.expectEqual(@as(u64, 7), gcd(7, 7));
    try testing.expectEqual(@as(u64, 5), gcd(5, 0)); // gcd(a, 0) is a
    try testing.expectEqual(@as(u64, 5), gcd(0, 5));
    try testing.expectEqual(@as(u64, 0), gcd(0, 0));
}

// #region overflow
test "lcm divides before multiplying, so it survives numbers a product would not" {
    // Just over 2^32 each: the product passes 2^64 and overflows, while the answer is about half of it.
    // Just *under* 2^32 is not enough - (2^32 - 4) * (2^32 - 6) still fits, which is worth knowing before
    // claiming a case overflows.
    const a: u64 = 4_294_967_298; // 2^32 + 2
    const b: u64 = 4_294_967_300; // 2^32 + 4
    const g = gcd(a, b);
    try testing.expectEqual(@as(u64, 2), g);
    // a / 2 * b is about 9.2 * 10^18, which fits in u64 (max 1.8 * 10^19).
    try testing.expectEqual(a / g * b, lcm(a, b));
    // And the naive order would have overflowed: a * b needs headroom it does not have.
    try testing.expect(@mulWithOverflow(a, b)[1] == 1);
}
// #endregion overflow

test "the extended version satisfies its identity, including when x or y is negative" {
    const e = extended(3, 5);
    try testing.expectEqual(@as(i64, 1), e.g);
    try testing.expectEqual(@as(i64, 1), 3 * e.x + 5 * e.y);
    try testing.expect(e.x < 0 or e.y < 0); // one of them must be
}

// #region cross
test "the identity holds for every pair up to 300" {
    var a: i64 = 0;
    while (a <= 300) : (a += 1) {
        var b: i64 = 0;
        while (b <= 300) : (b += 1) {
            const e = extended(a, b);
            // The identity itself.
            try testing.expectEqual(e.g, a * e.x + b * e.y);
            // And that g really is the greatest common divisor, checked by searching for it.
            if (a != 0 or b != 0) {
                var greatest: i64 = 1;
                var d: i64 = 1;
                while (d <= @max(a, b)) : (d += 1) {
                    if (@mod(a, d) == 0 and @mod(b, d) == 0) greatest = d;
                }
                try testing.expectEqual(greatest, e.g);
            }
        }
    }
}

test "gcd agrees with searching for the largest common divisor" {
    var rng = std.Random.DefaultPrng.init(246);
    const r = rng.random();
    for (0..2000) |_| {
        const a = r.intRangeAtMost(u64, 1, 5000);
        const b = r.intRangeAtMost(u64, 1, 5000);
        var greatest: u64 = 1;
        var d: u64 = 1;
        while (d <= @min(a, b)) : (d += 1) {
            if (a % d == 0 and b % d == 0) greatest = d;
        }
        try testing.expectEqual(greatest, gcd(a, b));
        // And lcm times gcd is the product, which is a different claim.
        try testing.expectEqual(a * b, lcm(a, b) * gcd(a, b));
    }
}

test "the linear solver is right exactly when the gcd divides the target" {
    var rng = std.Random.DefaultPrng.init(135);
    const r = rng.random();
    for (0..3000) |_| {
        const a = r.intRangeAtMost(i64, -40, 40);
        const b = r.intRangeAtMost(i64, -40, 40);
        const c = r.intRangeAtMost(i64, -80, 80);

        if (solveLinear(a, b, c)) |s| {
            try testing.expectEqual(c, a * s.x + b * s.y);
        } else {
            // It said no. Check no small solution exists, which is where one would be if any did.
            var x: i64 = -200;
            while (x <= 200) : (x += 1) {
                var y: i64 = -200;
                while (y <= 200) : (y += 1) {
                    try testing.expect(a * x + b * y != c);
                }
            }
        }
    }
}
// #endregion cross
