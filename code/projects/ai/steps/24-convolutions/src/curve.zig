//! Curves with more and more bends through noisy points, and holding their weights down.

const std = @import("std");
const sample = @import("sample.zig");
const solve = @import("regression.zig").solve;

// #region curve
/// The highest power of x that a curve can have.
pub const most = 15;

/// A line has the power 1. Each further power allows one more bend.
pub const Curve = struct {
    /// The bias, and then the weights of x, x², x³ and so on.
    weights: [most + 1]f64 = @splat(0),

    pub fn at(curve: Curve, x: f64) f64 {
        // From the back: ((c x + b) x + a) saves working out the powers.
        var sum: f64 = 0;
        var i = curve.weights.len;
        while (i > 0) : (i -= 1) sum = sum * x + curve.weights[i - 1];
        return sum;
    }

    /// The average squared mistake.
    pub fn loss(curve: Curve, xs: []const f64, ys: []const f64) f64 {
        var sum: f64 = 0;
        for (xs, ys) |x, y| sum += (curve.at(x) - y) * (curve.at(x) - y);
        return sum / @as(f64, @floatFromInt(xs.len));
    }

    /// All weights squared and added up, without the bias.
    pub fn size(curve: Curve) f64 {
        var sum: f64 = 0;
        for (curve.weights[1..]) |w| sum += w * w;
        return sum;
    }
};
// #endregion curve

// #region fit
/// The curve with the smallest loss + hold × size. The powers of x are columns, as in linear regression, and `hold` is added to the
/// diagonal of the equations. A tiny bit of it is always there: otherwise the equations for high powers are too much for an f64.
pub fn fit(xs: []const f64, ys: []const f64, power: usize, hold: f64) Curve {
    const count: f64 = @floatFromInt(xs.len);
    var left: [most + 1][most + 1]f64 = @splat(@splat(0));
    var right: [most + 1]f64 = @splat(0);
    for (xs, ys) |x, y| {
        var row: [most + 1]f64 = @splat(0);
        row[0] = 1;
        for (1..power + 1) |i| row[i] = row[i - 1] * x;
        for (&left, &right, row) |*sums, *sum, a| {
            for (sums, row) |*s, b| s.* += a * b / count;
            sum.* += a * y / count;
        }
    }
    for (1..most + 1) |i| left[i][i] += if (i <= power) @max(hold, 1e-10) else 1; // 1 × weight = 0 for those that aren't used
    return .{ .weights = solve(most + 1, left, right).? };
}
// #endregion fit

// #region data
/// What's really behind the points.
pub fn truth(x: f64) f64 {
    return @sin(4 * x);
}

/// Points around the truth, off by chance with the standard deviation 0.3. From -1 to 1 there's a slice for each point, so that
/// no large gaps are left.
pub fn points(random: std.Random, xs: []f64, ys: []f64) void {
    for (xs, ys, 0..) |*x, *y, i| {
        const slice = @as(f64, @floatFromInt(i)) + sample.uniform(random);
        x.* = 2 * slice / @as(f64, @floatFromInt(xs.len)) - 1;
        y.* = truth(x.*) + 0.3 * sample.normal(random);
    }
}
// #endregion data

// #region parts
/// How far off a kind of curve is, taken apart. `bias`: how far the average curve is from the truth. `variance`: how far
/// the single curves are from their average. Both squared.
pub const Parts = struct { bias: f64, variance: f64, both: f64 };

/// Learns again and again from 20 new points each time.
pub fn parts(random: std.Random, power: usize, hold: f64) Parts {
    const times = 300;
    const places = 41;
    var sum: [places]f64 = @splat(0);
    var squares: [places]f64 = @splat(0);
    var out: Parts = .{ .bias = 0, .variance = 0, .both = 0 };
    for (0..times) |_| {
        var xs: [20]f64 = undefined;
        var ys: [20]f64 = undefined;
        points(random, &xs, &ys);
        const curve = fit(&xs, &ys, power, hold);
        for (&sum, &squares, 0..) |*s, *q, i| {
            const x = place(i);
            const y = curve.at(x);
            s.* += y / times;
            q.* += y * y / times;
            out.both += (y - truth(x)) * (y - truth(x)) / (times * places);
        }
    }
    for (sum, squares, 0..) |mean, square, i| {
        const off = mean - truth(place(i));
        out.bias += off * off / places;
        out.variance += (square - mean * mean) / places;
    }
    return out;
}

/// 41 places from -0.8 to 0.8. Outside of that there may be no points at all, and curves with many bends go anywhere.
fn place(i: usize) f64 {
    return @as(f64, @floatFromInt(i)) / 25 - 0.8;
}
// #endregion parts

// #region test
test "without noise, a parabola is found again" {
    const xs = [_]f64{ -1, -0.5, 0, 0.3, 0.9 };
    var ys: [5]f64 = undefined;
    for (&ys, xs) |*y, x| y.* = 2 * x * x - x + 0.5;
    const curve = fit(&xs, &ys, 2, 0);
    for ([_]f64{ 0.5, -1, 2, 0 }, curve.weights[0..4]) |right, found| try std.testing.expectApproxEqAbs(right, found, 1e-6);
}

test "with more bends, the loss on what it learned only falls. On other points it turns up" {
    var prng: std.Random.DefaultPrng = .init(15);
    var xs: [20]f64 = undefined;
    var ys: [20]f64 = undefined;
    var other_xs: [500]f64 = undefined;
    var other_ys: [500]f64 = undefined;
    points(prng.random(), &xs, &ys);
    points(prng.random(), &other_xs, &other_ys);
    var last = std.math.inf(f64);
    var best = std.math.inf(f64);
    for (1..most + 1) |power| {
        const curve = fit(&xs, &ys, power, 0);
        const loss = curve.loss(&xs, &ys);
        try std.testing.expect(loss < last + 1e-4); // not 0, because of the tiny bit that holds the weights
        last = loss;
        best = @min(best, curve.loss(&other_xs, &other_ys));
    }
    try std.testing.expect(fit(&xs, &ys, most, 0).loss(&other_xs, &other_ys) > 2 * best);
}

test "holding down makes the weights smaller, down to a flat line at the mean" {
    var prng: std.Random.DefaultPrng = .init(5);
    var xs: [20]f64 = undefined;
    var ys: [20]f64 = undefined;
    points(prng.random(), &xs, &ys);
    var last = std.math.inf(f64);
    for ([_]f64{ 0, 1e-6, 1e-3, 0.1, 10 }) |hold| {
        const size = fit(&xs, &ys, most, hold).size();
        try std.testing.expect(size < last);
        last = size;
    }
    var mean: f64 = 0;
    for (ys) |y| mean += y / 20.0;
    try std.testing.expectApproxEqAbs(mean, fit(&xs, &ys, most, 1e9).at(0.7), 1e-6);
}

test "bias and variance add up to the whole mistake" {
    var prng: std.Random.DefaultPrng = .init(6);
    const line = parts(prng.random(), 1, 0);
    const wild = parts(prng.random(), 9, 0);
    for ([_]Parts{ line, wild }) |one| try std.testing.expectApproxEqRel(one.both, one.bias + one.variance, 1e-9);
    try std.testing.expect(line.bias > 10 * wild.bias);
    try std.testing.expect(wild.variance > line.variance);
}
// #endregion test
