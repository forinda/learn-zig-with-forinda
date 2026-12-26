//! Numbers by chance, and what becomes of them when you take averages.

const std = @import("std");

// #region draw
/// Something that gives a number by chance.
pub const Draw = *const fn (std.Random) f64;

/// Any number from 0 up to 1, all equally likely.
pub fn uniform(random: std.Random) f64 {
    return random.float(f64);
}

/// 1 to 6: cut the way from 0 to 1 into six equal pieces.
pub fn die(random: std.Random) f64 {
    return @floor(6 * uniform(random)) + 1;
}

/// 1 for yes and 0 for no. A number from 0 to 1 is below 0.3 in 30% of all cases.
pub fn yes(random: std.Random, chance: f64) f64 {
    return if (uniform(random) < chance) 1 else 0;
}

/// A number from the bell curve. Two even ones become a direction all round and a distance: that's a place in a round cloud,
/// and x is how far to the right it lies (Box and Muller, 1958).
pub fn normal(random: std.Random) f64 {
    const distance = @sqrt(-2 * @log(1 - uniform(random))); // 1 - u is never 0, and there's no ln of 0
    return distance * @cos(2 * std.math.pi * uniform(random));
}
// #endregion draw

// #region average
pub fn average(random: std.Random, draw: Draw, count: usize) f64 {
    var sum: f64 = 0;
    for (0..count) |_| sum += draw(random);
    return sum / @as(f64, @floatFromInt(count));
}

/// Fills the list with averages, each of `count` new numbers.
pub fn averages(out: []f64, random: std.Random, draw: Draw, count: usize) void {
    for (out) |*one| one.* = average(random, draw, count);
}

pub const Summary = struct { mean: f64, deviation: f64 };

/// The mean, and how far the numbers lie from it: the standard deviation, as in the neural network's Tables.
pub fn describe(numbers: []const f64) Summary {
    const count: f64 = @floatFromInt(numbers.len);
    var mean: f64 = 0;
    for (numbers) |x| mean += x / count;
    var variance: f64 = 0;
    for (numbers) |x| variance += (x - mean) * (x - mean) / (count - 1);
    return .{ .mean = mean, .deviation = @sqrt(variance) };
}
// #endregion average

// #region test
test "the same seed gives the same numbers" {
    var a: std.Random.DefaultPrng = .init(5);
    var b: std.Random.DefaultPrng = .init(5);
    for (0..100) |_| try std.testing.expectEqual(die(a.random()), die(b.random()));
}

test "a die shows each face equally often" {
    var prng: std.Random.DefaultPrng = .init(1);
    var faces: [6]u32 = @splat(0);
    for (0..60_000) |_| faces[@as(usize, @intFromFloat(die(prng.random()))) - 1] += 1;
    for (faces) |count| try std.testing.expectApproxEqAbs(@as(f64, 10_000), @as(f64, @floatFromInt(count)), 400);
}

test "the bell curve's numbers: 68% within 1 of the middle" {
    var prng: std.Random.DefaultPrng = .init(2);
    var numbers: [50_000]f64 = undefined;
    var near: f64 = 0;
    for (&numbers) |*x| {
        x.* = normal(prng.random());
        if (@abs(x.*) < 1) near += 1;
    }
    const all = describe(&numbers);
    try std.testing.expectApproxEqAbs(0, all.mean, 0.02);
    try std.testing.expectApproxEqAbs(1, all.deviation, 0.02);
    try std.testing.expectApproxEqAbs(0.6827, near / numbers.len, 0.01);
}

test "four times as many numbers: the averages lie half as far apart" {
    var prng: std.Random.DefaultPrng = .init(3);
    var list: [20_000]f64 = undefined;
    for ([_]Draw{ die, uniform, normal }) |draw| {
        averages(&list, prng.random(), draw, 10);
        const few = describe(&list);
        averages(&list, prng.random(), draw, 40);
        const many = describe(&list);
        try std.testing.expectApproxEqAbs(@as(f64, 2), few.deviation / many.deviation, 0.05);
    }
}
// #endregion test
