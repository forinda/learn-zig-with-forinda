//! The slope of the slope, and what it's good for: a curve that stands in for another one, and the right size of a step.

const std = @import("std");

// #region value
/// A number that knows its slope, and how fast that slope changes: its bend.
pub const Value = struct {
    y: f64,
    slope: f64,
    bend: f64,

    pub fn variable(x: f64) Value {
        return .{ .y = x, .slope = 1, .bend = 0 };
    }

    pub fn constant(c: f64) Value {
        return .{ .y = c, .slope = 0, .bend = 0 };
    }

    pub fn plus(a: Value, b: Value) Value {
        return .{ .y = a.y + b.y, .slope = a.slope + b.slope, .bend = a.bend + b.bend };
    }

    /// The product rule, and the product rule again for each of its two parts.
    pub fn times(a: Value, b: Value) Value {
        return .{
            .y = a.y * b.y,
            .slope = a.slope * b.y + a.y * b.slope,
            .bend = a.bend * b.y + 2 * a.slope * b.slope + a.y * b.bend,
        };
    }

    pub fn exp(u: Value) Value {
        const y = @exp(u.y);
        return .{ .y = y, .slope = y * u.slope, .bend = y * (u.slope * u.slope + u.bend) };
    }
};

pub const Function = *const fn (Value) Value;

/// The bend, measured: how far the middle is below the line between its two neighbours.
pub fn measured(function: Function, x: f64, h: f64) f64 {
    return (at(function, x + h) - 2 * at(function, x) + at(function, x - h)) / (h * h);
}

pub fn at(function: Function, x: f64) f64 {
    return function(.variable(x)).y;
}
// #endregion value

// #region near
/// What the function is about `h` away from here, by the slope alone: a straight line.
pub fn line(here: Value, h: f64) f64 {
    return here.y + here.slope * h;
}

/// The same with the bend: a parabola.
pub fn parabola(here: Value, h: f64) f64 {
    return here.y + here.slope * h + here.bend * h * h / 2;
}
// #endregion near

// #region series
/// e to the power of x, with only plus, times and divided by. Each part is the last one, times x, divided by its number.
pub fn exp(x: f64, parts: usize) f64 {
    var part: f64 = 1;
    var sum: f64 = 1;
    for (1..parts) |i| {
        part *= x / @as(f64, @floatFromInt(i));
        sum += part;
    }
    return sum;
}
// #endregion series

// #region newton
/// One step downhill whose size comes from the bend: straight to the lowest point of the parabola that fits here.
pub fn newton(function: Function, x: f64) f64 {
    const here = function(.variable(x));
    return x - here.slope / here.bend;
}
// #endregion newton

// #region functions
/// e^x - 2x: a curve whose lowest point is at ln 2.
pub fn dip(x: Value) Value {
    return x.exp().plus(x.times(.constant(-2)));
}

pub fn cube(x: Value) Value {
    return x.times(x).times(x);
}
// #endregion functions

// #region test
test "the bend by the rules, on paper and measured" {
    for ([_]f64{ -1, 0.5, 2 }) |x| {
        try std.testing.expectApproxEqAbs(6 * x, cube(.variable(x)).bend, 1e-12);
        try std.testing.expectApproxEqAbs(@exp(x), dip(.variable(x)).bend, 1e-12);
        try std.testing.expectApproxEqAbs(measured(dip, x, 1e-3), dip(.variable(x)).bend, 1e-5);
        // e^(x²) has the bend (4x² + 2) e^(x²).
        const bell = Value.variable(x).times(.variable(x)).exp();
        try std.testing.expectApproxEqRel((4 * x * x + 2) * @exp(x * x), bell.bend, 1e-12);
    }
}

test "half as far: the line is off by a quarter, the parabola by an eighth" {
    const here = Value.exp(.variable(1));
    const wide = 0.01;
    const lines = (at(Value.exp, 1 + wide) - line(here, wide)) / (at(Value.exp, 1 + wide / 2.0) - line(here, wide / 2.0));
    const parabolas = (at(Value.exp, 1 + wide) - parabola(here, wide)) / (at(Value.exp, 1 + wide / 2.0) - parabola(here, wide / 2.0));
    try std.testing.expectApproxEqAbs(4, lines, 0.05);
    try std.testing.expectApproxEqAbs(8, parabolas, 0.05);
}

test "e to the power of x from its series" {
    for ([_]f64{ -2, 0, 0.5, 1, 3 }) |x| try std.testing.expectApproxEqAbs(@exp(x), exp(x, 25), 1e-12);
}

test "on a x²/2, a rate under 2/a arrives and one above it flies away" {
    for ([_]f64{ 1, 4, 10 }) |a| {
        for ([_]f64{ 0.95, 1.05 }) |much| {
            const rate = much * 2 / a;
            var x: f64 = 1;
            for (0..200) |_| x -= rate * a * x;
            try std.testing.expectEqual(much < 1, @abs(x) < 1e-3);
        }
    }
}

test "Newton's steps find the lowest point fast" {
    var x: f64 = 2;
    for (0..7) |_| x = newton(dip, x);
    try std.testing.expectApproxEqAbs(@as(f64, @log(2.0)), x, 1e-12);
}
// #endregion test
