//! Yes or no: one neuron whose sum becomes a probability.

const std = @import("std");
const sample = @import("sample.zig");

// #region sigmoid
/// Turns any number into one between 0 and 1.
pub fn sigmoid(z: f64) f64 {
    return 1 / (1 + @exp(-z));
}

/// What an answer costs: minus the logarithm of the probability that the model gave to what's true. Written so that nothing
/// gets too large for an f64, even if `z` is 1000.
pub fn cost(z: f64, yes: bool) f64 {
    const against = if (yes) -z else z;
    return @max(against, 0) + @log(1 + @exp(-@abs(against)));
}
// #endregion sigmoid

// #region model
pub fn Model(comptime inputs: usize) type {
    return struct {
        const Self = @This();

        weights: [inputs]f64 = @splat(0),
        bias: f64 = 0,

        /// The sum, as in every neuron. Above 0 it's a yes.
        pub fn score(model: Self, x: [inputs]f64) f64 {
            var sum = model.bias;
            for (model.weights, x) |w, number| sum += w * number;
            return sum;
        }

        pub fn chance(model: Self, x: [inputs]f64) f64 {
            return sigmoid(model.score(x));
        }

        pub fn loss(model: Self, xs: []const [inputs]f64, answers: []const bool) f64 {
            var sum: f64 = 0;
            for (xs, answers) |x, yes| sum += cost(model.score(x), yes);
            return sum / @as(f64, @floatFromInt(xs.len));
        }

        /// The slopes of the loss, for each weight and then for the bias: how far the probability is from the truth, times the
        /// input.
        pub fn slopes(model: Self, xs: []const [inputs]f64, answers: []const bool) [inputs + 1]f64 {
            const count: f64 = @floatFromInt(xs.len);
            var out: [inputs + 1]f64 = @splat(0);
            for (xs, answers) |x, yes| {
                const off = model.chance(x) - @as(f64, if (yes) 1 else 0);
                for (&out, x ++ .{1}) |*slope, number| slope.* += off * number / count;
            }
            return out;
        }

        pub fn step(model: Self, xs: []const [inputs]f64, answers: []const bool, rate: f64) Self {
            const down = model.slopes(xs, answers);
            var out = model;
            for (&out.weights, down[0..inputs]) |*w, slope| w.* -= rate * slope;
            out.bias -= rate * down[inputs];
            return out;
        }

        /// The share of right answers.
        pub fn right(model: Self, xs: []const [inputs]f64, answers: []const bool) f64 {
            var count: f64 = 0;
            for (xs, answers) |x, yes| {
                if ((model.score(x) > 0) == yes) count += 1;
            }
            return count / @as(f64, @floatFromInt(xs.len));
        }
    };
}
// #endregion model

// #region riders
/// Made-up riders: how heavy they are, in kg, and their best sprint, in watts. Is it a sprinter?
pub fn riders(random: std.Random, xs: [][2]f64, sprinters: []bool) void {
    for (xs, sprinters) |*x, *sprinter| {
        sprinter.* = random.boolean();
        const n = [_]f64{ sample.normal(random), sample.normal(random) };
        x.* = if (sprinter.*) .{ 76 + 6 * n[0], 1300 + 150 * n[1] } else .{ 65 + 6 * n[0], 1000 + 150 * n[1] };
    }
}
// #endregion riders

// #region test
test "the sigmoid: a half at 0, the same on both sides, and never beyond 0 and 1" {
    try std.testing.expectEqual(0.5, sigmoid(0));
    for ([_]f64{ 0.5, 2, 8 }) |z| {
        try std.testing.expectApproxEqAbs(1, sigmoid(z) + sigmoid(-z), 1e-12);
        // It undoes the logarithm of the odds.
        try std.testing.expectApproxEqAbs(z, @log(sigmoid(z) / (1 - sigmoid(z))), 1e-9);
    }
    for ([_]f64{ -1000, 1000 }) |z| try std.testing.expect(sigmoid(z) >= 0 and sigmoid(z) <= 1);
}

test "the cost is minus ln of the probability, and it holds out at 1000" {
    for ([_]f64{ -3, 0, 2 }) |z| {
        try std.testing.expectApproxEqAbs(-@log(sigmoid(z)), cost(z, true), 1e-12);
        try std.testing.expectApproxEqAbs(-@log(1 - sigmoid(z)), cost(z, false), 1e-12);
    }
    try std.testing.expectEqual(1000, cost(1000, false));
}

test "the slopes agree with measured ones" {
    var prng: std.Random.DefaultPrng = .init(2);
    var xs: [20][2]f64 = undefined;
    var answers: [20]bool = undefined;
    for (&xs, &answers) |*x, *yes| {
        x.* = .{ sample.normal(prng.random()), sample.normal(prng.random()) };
        yes.* = prng.random().boolean();
    }
    const model: Model(2) = .{ .weights = .{ 0.7, -1.2 }, .bias = 0.3 };
    const slopes = model.slopes(&xs, &answers);
    const h = 1e-5;
    for (0..3) |i| {
        var more = model;
        var less = model;
        if (i < 2) {
            more.weights[i] += h;
            less.weights[i] -= h;
        } else {
            more.bias += h;
            less.bias -= h;
        }
        const measured = (more.loss(&xs, &answers) - less.loss(&xs, &answers)) / (2 * h);
        try std.testing.expectApproxEqAbs(measured, slopes[i], 1e-8);
    }
}

test "it learns to tell two clouds apart" {
    var prng: std.Random.DefaultPrng = .init(4);
    var xs: [200][2]f64 = undefined;
    var answers: [200]bool = undefined;
    for (&xs, &answers) |*x, *yes| {
        yes.* = prng.random().boolean();
        const middle: f64 = if (yes.*) 2 else -2;
        x.* = .{ middle + sample.normal(prng.random()), sample.normal(prng.random()) };
    }
    var model: Model(2) = .{};
    for (0..300) |_| model = model.step(&xs, &answers, 0.5);
    try std.testing.expect(model.right(&xs, &answers) > 0.95);
    // Only the first number says anything.
    try std.testing.expect(@abs(model.weights[0]) > 5 * @abs(model.weights[1]));
}
// #endregion test
