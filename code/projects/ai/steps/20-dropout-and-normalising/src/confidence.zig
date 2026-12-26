//! How sure can you be of a number that comes from a sample? Draw the sample again and again.

const std = @import("std");

// #region interval
pub const Interval = struct {
    low: f64,
    high: f64,

    /// From where to where the middle 95% of these numbers go. It puts them in order.
    pub fn middle(numbers: []f64) Interval {
        std.mem.sort(f64, numbers, {}, std.sort.asc(f64));
        const cut = numbers.len / 40; // 2.5% at each end
        return .{ .low = numbers[cut], .high = numbers[numbers.len - 1 - cut] };
    }

    pub fn holds(interval: Interval, x: f64) bool {
        return interval.low <= x and x <= interval.high;
    }
};
// #endregion interval

// #region bootstrap
/// Draws a sample as large as the first one from the first one, and takes its mean. Some numbers come up twice, others not at all.
pub fn redraw(random: std.Random, numbers: []const f64) f64 {
    var sum: f64 = 0;
    for (numbers) |_| sum += numbers[random.uintLessThan(usize, numbers.len)];
    return sum / @as(f64, @floatFromInt(numbers.len));
}

/// Where the mean of these numbers may well be: draw them again as often as `scratch` is long, and take the middle 95%.
pub fn bootstrap(random: std.Random, numbers: []const f64, scratch: []f64) Interval {
    for (scratch) |*mean| mean.* = redraw(random, numbers);
    return .middle(scratch);
}
// #endregion bootstrap

// #region luck
/// If both were equally good, each difference could just as well have gone the other way. How often does that alone give a mean
/// that's as far from 0 as the real one?
pub fn luck(random: std.Random, differences: []const f64, rounds: usize) f64 {
    var real: f64 = 0;
    for (differences) |d| real += d;
    var as_far: f64 = 0;
    for (0..rounds) |_| {
        var sum: f64 = 0;
        for (differences) |d| sum += if (random.boolean()) d else -d;
        if (@abs(sum) >= @abs(real)) as_far += 1;
    }
    return as_far / @as(f64, @floatFromInt(rounds));
}
// #endregion luck

// #region trial
/// Fills the list with 1 for right and 0 for wrong, for a model that's right with this chance. Returns the share.
pub fn trial(random: std.Random, answers: []f64, chance: f64) f64 {
    var right: f64 = 0;
    for (answers) |*answer| {
        answer.* = if (random.float(f64) < chance) 1 else 0;
        right += answer.*;
    }
    return right / @as(f64, @floatFromInt(answers.len));
}
// #endregion trial

// #region test
test "the middle 95% of 0 to 999" {
    var numbers: [1000]f64 = undefined;
    for (&numbers, 0..) |*x, i| x.* = @floatFromInt(999 - i); // the wrong way round
    const middle: Interval = .middle(&numbers);
    try std.testing.expectEqual(25, middle.low);
    try std.testing.expectEqual(974, middle.high);
}

test "in about 95 of 100 trials, the interval holds the truth" {
    var prng: std.Random.DefaultPrng = .init(4);
    const random = prng.random();
    var answers: [150]f64 = undefined;
    var scratch: [400]f64 = undefined;
    var held: f64 = 0;
    for (0..400) |_| {
        _ = trial(random, &answers, 0.8);
        if (bootstrap(random, &answers, &scratch).holds(0.8)) held += 1;
    }
    // The standard deviation of such a share is about 1.1%, so 3.5% is a little more than three of them.
    try std.testing.expectApproxEqAbs(@as(f64, 0.95), held / 400, 0.035);
}

test "it's as wide as the square root of n says" {
    var prng: std.Random.DefaultPrng = .init(5);
    var answers: [1000]f64 = undefined;
    for (&answers, 0..) |*answer, i| answer.* = if (i < 900) 1 else 0;
    var scratch: [2000]f64 = undefined;
    const interval = bootstrap(prng.random(), &answers, &scratch);
    const deviation = @sqrt(0.9 * 0.1 / 1000.0);
    try std.testing.expectApproxEqAbs(0.9 - 1.96 * deviation, interval.low, 0.003);
    try std.testing.expectApproxEqAbs(0.9 + 1.96 * deviation, interval.high, 0.003);
}

test "luck: ten differences that all go one way, and ten that cancel out" {
    var prng: std.Random.DefaultPrng = .init(6);
    // Only 2 of the 1024 ways are as far from 0: all up, and all down.
    try std.testing.expectApproxEqAbs(2.0 / 1024.0, luck(prng.random(), &@as([10]f64, @splat(1)), 100_000), 0.001);
    try std.testing.expectEqual(1, luck(prng.random(), &.{ 1, -1, 1, -1, 1, -1, 1, -1, 1, -1 }, 1000));
}
// #endregion test
