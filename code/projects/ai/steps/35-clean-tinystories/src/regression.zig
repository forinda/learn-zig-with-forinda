//! A straight line, or a plane, through data: exactly, and by walking downhill.

const std = @import("std");
const sample = @import("sample.zig");

// #region model
/// A weight for each input, and a bias.
pub fn Model(comptime inputs: usize) type {
    return struct {
        const Self = @This();

        weights: [inputs]f64 = @splat(0),
        bias: f64 = 0,

        pub fn answer(model: Self, x: [inputs]f64) f64 {
            var sum = model.bias;
            for (model.weights, x) |w, number| sum += w * number;
            return sum;
        }

        /// The average squared mistake.
        pub fn loss(model: Self, xs: []const [inputs]f64, ys: []const f64) f64 {
            var sum: f64 = 0;
            for (xs, ys) |x, y| sum += (model.answer(x) - y) * (model.answer(x) - y);
            return sum / @as(f64, @floatFromInt(xs.len));
        }
        // #endregion model

        // #region descend
        /// One step downhill.
        pub fn step(model: Self, xs: []const [inputs]f64, ys: []const f64, rate: f64) Self {
            const count: f64 = @floatFromInt(xs.len);
            var out = model;
            for (xs, ys) |x, y| {
                const slope = 2 * (model.answer(x) - y) / count;
                for (&out.weights, x) |*w, number| w.* -= rate * slope * number;
                out.bias -= rate * slope;
            }
            return out;
        }
        // #endregion descend

        // #region exact
        /// The lowest place of the loss, where all slopes are 0. That's one equation for each weight, and one for the bias.
        /// `null` if there isn't just one such place.
        pub fn exact(xs: []const [inputs]f64, ys: []const f64) ?Self {
            const size = inputs + 1;
            var left: [size][size]f64 = @splat(@splat(0));
            var right: [size]f64 = @splat(0);
            for (xs, ys) |x, y| {
                const row = x ++ .{1}; // the bias is a weight whose input is always 1
                for (&left, &right, row) |*sums, *sum, a| {
                    for (sums, row) |*s, b| s.* += a * b;
                    sum.* += a * y;
                }
            }
            const found = solve(size, left, right) orelse return null;
            return .{ .weights = found[0..inputs].*, .bias = found[inputs] };
        }
        // #endregion exact
    };
}

// #region solve
/// Finds the numbers that fit all equations at once (Gauss). `left` has a row for each equation.
pub fn solve(comptime size: usize, left: [size][size]f64, right: [size]f64) ?[size]f64 {
    var a = left;
    var b = right;
    for (0..size) |i| {
        // The row with the largest number in this column comes first: dividing by a tiny one would spoil all digits.
        var top = i;
        for (i + 1..size) |row| if (@abs(a[row][i]) > @abs(a[top][i])) {
            top = row;
        };
        if (@abs(a[top][i]) < 1e-12) return null;
        std.mem.swap([size]f64, &a[i], &a[top]);
        std.mem.swap(f64, &b[i], &b[top]);
        // Take away as much of it from every other row that its number in this column becomes 0.
        for (0..size) |row| {
            if (row == i) continue;
            const times = a[row][i] / a[i][i];
            for (&a[row], a[i]) |*number, above| number.* -= times * above;
            b[row] -= times * b[i];
        }
    }
    for (&b, 0..) |*number, i| number.* /= a[i][i];
    return b;
}
// #endregion solve

// #region scale
/// Moves each input to the mean 0 and the standard deviation 1.
pub fn Scale(comptime inputs: usize) type {
    return struct {
        const Self = @This();

        mean: [inputs]f64 = @splat(0),
        deviation: [inputs]f64 = @splat(0),

        pub fn of(xs: []const [inputs]f64) Self {
            const count: f64 = @floatFromInt(xs.len);
            var scale: Self = .{};
            for (xs) |x| for (&scale.mean, x) |*mean, number| {
                mean.* += number / count;
            };
            for (xs) |x| for (&scale.deviation, x, scale.mean) |*sum, number, mean| {
                sum.* += (number - mean) * (number - mean) / count;
            };
            for (&scale.deviation) |*sum| sum.* = @sqrt(sum.*);
            return scale;
        }

        pub fn apply(scale: Self, x: [inputs]f64) [inputs]f64 {
            var out: [inputs]f64 = undefined;
            for (&out, x, scale.mean, scale.deviation) |*new, number, mean, deviation| new.* = (number - mean) / deviation;
            return out;
        }
    };
}
// #endregion scale

// #region rides
/// Made-up rides: kilometres and metres uphill, and how many minutes they took. In truth it's 2.2 minutes for each kilometre, 0.06
/// for each metre uphill, 8 for getting ready, and chance.
pub fn rides(random: std.Random, xs: [][2]f64, ys: []f64) void {
    for (xs, ys) |*x, *y| {
        x.* = .{ @round(20 + 100 * sample.uniform(random)), @round(2000 * sample.uniform(random)) };
        y.* = @round(2.2 * x[0] + 0.06 * x[1] + 8 + 10 * sample.normal(random));
    }
}
// #endregion rides

// #region test
test "equations worked out on paper" {
    // 14 w + 6 b = 23 and 6 w + 3 b = 10
    const found = solve(2, .{ .{ 14, 6 }, .{ 6, 3 } }, .{ 23, 10 }).?;
    try std.testing.expectApproxEqAbs(1.5, found[0], 1e-12);
    try std.testing.expectApproxEqAbs(1.0 / 3.0, found[1], 1e-12);
    // The second equation is only the first one, twice: any number of answers.
    try std.testing.expectEqual(null, solve(2, .{ .{ 1, 2 }, .{ 2, 4 } }, .{ 3, 6 }));
    // A 0 at the top left is no problem, if the rows get swapped.
    try std.testing.expectEqual([2]f64{ 5, 3 }, solve(2, .{ .{ 0, 1 }, .{ 1, 0 } }, .{ 3, 5 }).?);
}

test "without chance, it finds the numbers the data was made with" {
    const xs = [_][2]f64{ .{ 1, 0 }, .{ 0, 1 }, .{ 2, 3 }, .{ -1, 4 }, .{ 5, 5 } };
    var ys: [5]f64 = undefined;
    for (&ys, xs) |*y, x| y.* = 3 * x[0] - 2 * x[1] + 7;
    const model = Model(2).exact(&xs, &ys).?;
    try std.testing.expectApproxEqAbs(3, model.weights[0], 1e-9);
    try std.testing.expectApproxEqAbs(-2, model.weights[1], 1e-9);
    try std.testing.expectApproxEqAbs(7, model.bias, 1e-9);
}

test "walking downhill ends at the exact answer" {
    var prng: std.Random.DefaultPrng = .init(12);
    var xs: [40][2]f64 = undefined;
    var ys: [40]f64 = undefined;
    rides(prng.random(), &xs, &ys);
    const scale: Scale(2) = .of(&xs);
    for (&xs) |*x| x.* = scale.apply(x.*);

    const exact = Model(2).exact(&xs, &ys).?;
    var walker: Model(2) = .{};
    for (0..200) |_| walker = walker.step(&xs, &ys, 0.3);
    try std.testing.expectApproxEqAbs(exact.weights[0], walker.weights[0], 1e-6);
    try std.testing.expectApproxEqAbs(exact.weights[1], walker.weights[1], 1e-6);
    try std.testing.expectApproxEqAbs(exact.bias, walker.bias, 1e-6);
}

test "scaled inputs have the mean 0 and the deviation 1, and give the same answers" {
    var prng: std.Random.DefaultPrng = .init(3);
    var xs: [30][2]f64 = undefined;
    var ys: [30]f64 = undefined;
    rides(prng.random(), &xs, &ys);
    const scale: Scale(2) = .of(&xs);
    var scaled: [30][2]f64 = undefined;
    for (&scaled, xs) |*new, x| new.* = scale.apply(x);
    const again: Scale(2) = .of(&scaled);
    for (again.mean, again.deviation) |mean, deviation| {
        try std.testing.expectApproxEqAbs(0, mean, 1e-9);
        try std.testing.expectApproxEqAbs(1, deviation, 1e-9);
    }
    const plain = Model(2).exact(&xs, &ys).?;
    const other = Model(2).exact(&scaled, &ys).?;
    for (xs, scaled) |x, new| try std.testing.expectApproxEqAbs(plain.answer(x), other.answer(new), 1e-6);
}
// #endregion test
