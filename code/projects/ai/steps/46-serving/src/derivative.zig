//! How steep a function is at a place: measured with two points, and worked out by rules.

const std = @import("std");

// #region measured
/// The slope of the line through two points of the graph, one at `x` and one `h` further on.
pub fn between(function: *const fn (Value) Value, x: f64, h: f64) f64 {
    return (at(function, x + h) - at(function, x)) / h;
}

/// The same, with one point on each side of `x`. It's much closer to the slope at `x` itself.
pub fn measured(function: *const fn (Value) Value, x: f64, h: f64) f64 {
    return (at(function, x + h) - at(function, x - h)) / (2 * h);
}

/// Just the number that comes out.
pub fn at(function: *const fn (Value) Value, x: f64) f64 {
    return function(.variable(x)).y;
}
// #endregion measured

// #region value
/// A number that knows how steep it is: how much it changes when x changes by 1, if it went on like this.
pub const Value = struct {
    y: f64,
    slope: f64,

    /// x itself: 1 more is 1 more.
    pub fn variable(x: f64) Value {
        return .{ .y = x, .slope = 1 };
    }

    /// A number that has nothing to do with x.
    pub fn constant(c: f64) Value {
        return .{ .y = c, .slope = 0 };
    }

    pub fn plus(a: Value, b: Value) Value {
        return .{ .y = a.y + b.y, .slope = a.slope + b.slope };
    }

    /// The product rule: a grows while b holds still, and b grows while a does.
    pub fn times(a: Value, b: Value) Value {
        return .{ .y = a.y * b.y, .slope = a.slope * b.y + a.y * b.slope };
    }

    /// The chain rule: the slope of e^u for u is e^u, times the slope that u has already.
    pub fn exp(u: Value) Value {
        return .{ .y = @exp(u.y), .slope = @exp(u.y) * u.slope };
    }

    /// The chain rule again, with 1/u.
    pub fn ln(u: Value) Value {
        return .{ .y = @log(u.y), .slope = 1 / u.y * u.slope };
    }
};
// #endregion value

// #region examples
pub fn square(x: Value) Value {
    return x.times(x);
}

/// x³/4 - 2x: up, down, and up again.
pub fn hills(x: Value) Value {
    return x.times(x).times(x).times(.constant(0.25)).plus(x.times(.constant(-2)));
}

/// A formula, and its slope as you'd work it out on paper.
pub const Example = struct { name: []const u8, function: *const fn (Value) Value, paper: *const fn (f64) f64 };

pub const examples = [_]Example{
    .{ .name = "x^2", .function = square, .paper = struct {
        fn slope(x: f64) f64 {
            return 2 * x;
        }
    }.slope },
    .{ .name = "x^3/4 - 2x", .function = hills, .paper = struct {
        fn slope(x: f64) f64 {
            return 0.75 * x * x - 2;
        }
    }.slope },
    .{ .name = "e^x", .function = Value.exp, .paper = struct {
        fn slope(x: f64) f64 {
            return @exp(x);
        }
    }.slope },
    .{ .name = "ln x", .function = Value.ln, .paper = struct {
        fn slope(x: f64) f64 {
            return 1 / x;
        }
    }.slope },
    // The product rule.
    .{ .name = "x^2 e^x", .function = struct {
        fn f(x: Value) Value {
            return x.times(x).times(x.exp());
        }
    }.f, .paper = struct {
        fn slope(x: f64) f64 {
            return 2 * x * @exp(x) + x * x * @exp(x);
        }
    }.slope },
    // The chain rule.
    .{ .name = "(2x + 1)^2", .function = struct {
        fn f(x: Value) Value {
            return square(x.times(.constant(2)).plus(.constant(1)));
        }
    }.f, .paper = struct {
        fn slope(x: f64) f64 {
            return 2 * (2 * x + 1) * 2;
        }
    }.slope },
    .{ .name = "ln(x^2 + 1)", .function = struct {
        fn f(x: Value) Value {
            return square(x).plus(.constant(1)).ln();
        }
    }.f, .paper = struct {
        fn slope(x: f64) f64 {
            return 2 * x / (x * x + 1);
        }
    }.slope },
};
// #endregion examples

// #region test
test "every rule agrees with the slope on paper, and with the measured one" {
    for (examples) |example| {
        var x: f64 = 0.25; // ln has no answer for 0 and below
        while (x <= 4) : (x += 0.25) {
            const carried = example.function(.variable(x)).slope;
            try std.testing.expectApproxEqRel(example.paper(x), carried, 1e-12);
            try std.testing.expectApproxEqAbs(measured(example.function, x, 1e-5), carried, 1e-6);
        }
    }
}

test "the product rule" {
    // 3 + x and 2 + x at x = 0: 1 more each, so 2 + 3 more in all.
    const a: Value = .{ .y = 3, .slope = 1 };
    const b: Value = .{ .y = 2, .slope = 1 };
    try std.testing.expectEqual(5, a.times(b).slope);
}

test "the slope of x^2 between two points is 2x + h" {
    for ([_]f64{ 2, 1, 0.5, 0.25 }) |h| try std.testing.expectEqual(2 + h, between(square, 1, h));
}

test "a point on each side is closer, and half of h is four times as close" {
    const e = std.math.e;
    try std.testing.expect(@abs(measured(Value.exp, 1, 0.1) - e) < @abs(between(Value.exp, 1, 0.1) - e) / 10);
    const wide = @abs(measured(Value.exp, 1, 0.1) - e);
    const narrow = @abs(measured(Value.exp, 1, 0.05) - e);
    try std.testing.expectApproxEqRel(4, wide / narrow, 0.01);
}
// #endregion test
