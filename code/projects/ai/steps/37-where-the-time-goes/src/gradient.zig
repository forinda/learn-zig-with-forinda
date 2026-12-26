//! One slope for each number that goes in: the gradient. And walking downhill along it.

const std = @import("std");

// #region value
/// A number that knows how much it changes with each of `count` numbers.
pub fn Value(comptime count: usize) type {
    return struct {
        y: f64,
        slopes: [count]f64,

        const Self = @This();

        /// One of the numbers that go in. It changes with itself, and with none of the others.
        pub fn variable(x: f64, which: usize) Self {
            var slopes: [count]f64 = @splat(0);
            slopes[which] = 1;
            return .{ .y = x, .slopes = slopes };
        }

        pub fn constant(c: f64) Self {
            return .{ .y = c, .slopes = @splat(0) };
        }

        pub fn plus(a: Self, b: Self) Self {
            var out: Self = .{ .y = a.y + b.y, .slopes = undefined };
            for (&out.slopes, a.slopes, b.slopes) |*slope, da, db| slope.* = da + db;
            return out;
        }

        /// The product rule, once for each number that goes in.
        pub fn times(a: Self, b: Self) Self {
            var out: Self = .{ .y = a.y * b.y, .slopes = undefined };
            for (&out.slopes, a.slopes, b.slopes) |*slope, da, db| slope.* = da * b.y + a.y * db;
            return out;
        }
    };
}
// #endregion value

// #region gradient
const Two = Value(2);
pub const Point = [2]f64;
pub const Land = *const fn (Two, Two) Two;

pub fn height(land: Land, p: Point) f64 {
    return land(.constant(p[0]), .constant(p[1])).y;
}

/// How steep it is to the east, and how steep to the north.
pub fn gradient(land: Land, p: Point) Point {
    return land(.variable(p[0], 0), .variable(p[1], 1)).slopes;
}

/// The same, measured: move one number at a time, and leave the other alone.
pub fn measured(land: Land, p: Point, h: f64) Point {
    var out: Point = undefined;
    for (&out, 0..) |*slope, i| {
        var more = p;
        var less = p;
        more[i] += h;
        less[i] -= h;
        slope.* = (height(land, more) - height(land, less)) / (2 * h);
    }
    return out;
}

/// How steep it is in a direction, in degrees from the east: the dot product of the gradient and an arrow of length 1.
pub fn towards(slopes: Point, degrees: f64) f64 {
    const angle = std.math.degreesToRadians(degrees);
    return slopes[0] * @cos(angle) + slopes[1] * @sin(angle);
}

/// One step downhill: against the gradient.
pub fn step(land: Land, p: Point, rate: f64) Point {
    const slopes = gradient(land, p);
    return .{ p[0] - rate * slopes[0], p[1] - rate * slopes[1] };
}
// #endregion gradient

// #region lands
/// x² + xy + 2y²: a bowl that lies a little askew.
pub fn bowl(x: Two, y: Two) Two {
    return x.times(x).plus(x.times(y)).plus(y.times(y).times(.constant(2)));
}

/// x²/10 + y²: a long valley. Steep at the sides, and nearly level along the bottom.
pub fn valley(x: Two, y: Two) Two {
    return x.times(x).times(.constant(0.1)).plus(y.times(y));
}

/// (x² - 4)²/16 + y²: two hollows, at -2 and 2, with a pass between them.
pub fn hollows(x: Two, y: Two) Two {
    const far = x.times(x).plus(.constant(-4));
    return far.times(far).times(.constant(1.0 / 16.0)).plus(y.times(y));
}
// #endregion lands

// #region test
test "the slopes agree with the ones on paper, and with the measured ones" {
    // For x² + xy + 2y² they're 2x + y and x + 4y.
    try std.testing.expectEqual(Point{ 5, 6 }, gradient(bowl, .{ 2, 1 }));
    for ([_]Land{ bowl, valley, hollows }) |land| {
        for ([_]Point{ .{ 2, 1 }, .{ -3, 0.5 }, .{ 0, 0 }, .{ 0.25, -2 } }) |p| {
            for (gradient(land, p), measured(land, p, 1e-5)) |slope, m| try std.testing.expectApproxEqAbs(m, slope, 1e-6);
        }
    }
}

test "no direction is steeper than the gradient's own, and across it's level" {
    const slopes = gradient(bowl, .{ 2, 1 });
    const own = std.math.radiansToDegrees(std.math.atan2(slopes[1], slopes[0]));
    const steepest = std.math.hypot(slopes[0], slopes[1]);
    try std.testing.expectApproxEqAbs(steepest, towards(slopes, own), 1e-12);
    try std.testing.expectApproxEqAbs(0, towards(slopes, own + 90), 1e-12);
    for (0..360) |degrees| try std.testing.expect(towards(slopes, @floatFromInt(degrees)) <= steepest);
}

test "downhill to the bottom" {
    var p: Point = .{ 5, 1 };
    for (0..200) |_| p = step(valley, p, 0.5);
    for (p) |number| try std.testing.expectApproxEqAbs(0, number, 1e-6);
}

test "two hollows: where you start decides where you end, and on the pass nothing happens" {
    for ([_]f64{ -1, 1 }) |side| {
        var p: Point = .{ side * 0.1, 1 };
        for (0..200) |_| p = step(hollows, p, 0.2);
        try std.testing.expectApproxEqAbs(side * 2, p[0], 1e-6);
    }
    try std.testing.expectEqual(Point{ 0, 0 }, gradient(hollows, .{ 0, 0 }));
}
// #endregion test
