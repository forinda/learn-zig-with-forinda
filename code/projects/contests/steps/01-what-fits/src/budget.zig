//! How many operations a growth rate costs at a given input size, and whether that fits a budget.
//!
//! This is the arithmetic you do before writing any code: the constraints give you `n`, the time limit gives you a
//! budget, and the two together rule out most of the algorithms you might have reached for.

const std = @import("std");

/// The growth rates worth checking. `n_sqrt_n` is n√n, which turns up often enough to be worth naming.
pub const Growth = enum {
    log_n,
    n,
    n_log_n,
    n_sqrt_n,
    n_squared,
    n_cubed,
    two_pow_n,

    pub fn label(g: Growth) []const u8 {
        return switch (g) {
            .log_n => "log n",
            .n => "n",
            .n_log_n => "n log n",
            .n_sqrt_n => "n sqrt n",
            .n_squared => "n^2",
            .n_cubed => "n^3",
            .two_pow_n => "2^n",
        };
    }
};

// #region saturate
/// Multiply without wrapping: once a count is past what a u64 holds, the exact value stopped mattering.
fn mul(a: u64, b: u64) u64 {
    return std.math.mul(u64, a, b) catch std.math.maxInt(u64);
}
// #endregion saturate

/// Roughly how many basic operations `n` inputs cost at this growth rate.
///
/// Rough is the point. Constant factors are left out because you cannot know them before you write the code, and
/// the decision this feeds — which algorithms are even worth trying — survives being wrong by a factor of two.
// #region steps
pub fn steps(g: Growth, n: u64) u64 {
    if (n == 0) return 0;
    const log = std.math.log2_int(u64, n); // floor, and n is at least 1 here
    const root = std.math.sqrt(n);
    return switch (g) {
        .log_n => @max(log, 1),
        .n => n,
        .n_log_n => mul(n, @max(log, 1)),
        .n_sqrt_n => mul(n, root),
        .n_squared => mul(n, n),
        .n_cubed => mul(mul(n, n), n),
        .two_pow_n => if (n >= 64) std.math.maxInt(u64) else @as(u64, 1) << @intCast(n),
    };
}

// #endregion steps

/// Does this growth rate stay inside the budget at this input size?
pub fn fits(g: Growth, n: u64, budget: u64) bool {
    return steps(g, n) <= budget;
}

test "steps counts what the growth rate costs" {
    try std.testing.expectEqual(@as(u64, 1_000_000), steps(.n_squared, 1_000));
    try std.testing.expectEqual(@as(u64, 1_000_000_000), steps(.n_cubed, 1_000));
    try std.testing.expectEqual(@as(u64, 10), steps(.log_n, 1_024));
    try std.testing.expectEqual(@as(u64, 1_024 * 10), steps(.n_log_n, 1_024));
    try std.testing.expectEqual(@as(u64, 1_024 * 32), steps(.n_sqrt_n, 1_024));
}

test "an empty input costs nothing, and one input costs at least one step" {
    for (std.enums.values(Growth)) |g| {
        try std.testing.expectEqual(@as(u64, 0), steps(g, 0));
        try std.testing.expect(steps(g, 1) >= 1);
    }
}

test "a count too large for a u64 saturates instead of wrapping" {
    // 2^64 and (10^7)^3 both pass what a u64 holds. Wrapping would make them look small, and an algorithm that
    // cannot finish this century would be reported as fitting.
    try std.testing.expectEqual(std.math.maxInt(u64), steps(.two_pow_n, 64));
    try std.testing.expectEqual(std.math.maxInt(u64), steps(.n_cubed, 10_000_000));
    try std.testing.expect(!fits(.two_pow_n, 64, std.math.maxInt(u64) - 1));
}

test "a budget of a hundred million rules out the quadratic solution at n = 100000" {
    const budget: u64 = 100_000_000;
    try std.testing.expect(fits(.n_log_n, 1_000_000, budget));
    try std.testing.expect(fits(.n_squared, 10_000, budget));
    try std.testing.expect(!fits(.n_squared, 100_000, budget));
    try std.testing.expect(!fits(.two_pow_n, 40, budget));
}
