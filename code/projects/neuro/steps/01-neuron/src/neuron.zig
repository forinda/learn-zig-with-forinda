//! One neuron: a few inputs, a weight for each, and a bias, added up into one number.

const std = @import("std");

// #region dot
/// The dot product: each input times its own weight, all added up. The two must be the same length.
pub fn dot(inputs: []const f32, weights: []const f32) f32 {
    var total: f32 = 0;
    for (inputs, weights) |x, w| total += x * w;
    return total;
}
// #endregion dot

// #region neuron
/// A neuron with two inputs. Its answer is yes when its sum is above 0.
pub const Neuron = struct {
    weights: [2]f32,
    bias: f32,

    pub fn sum(n: Neuron, inputs: [2]f32) f32 {
        return dot(&inputs, &n.weights) + n.bias;
    }

    pub fn fires(n: Neuron, inputs: [2]f32) bool {
        return n.sum(inputs) > 0;
    }
};
// #endregion neuron

/// Every pair of yes (1) and no (0).
pub const cases = [4][2]f32{ .{ 0, 0 }, .{ 0, 1 }, .{ 1, 0 }, .{ 1, 1 } };

// #region search
/// Tries every neuron with weights and bias from -2 to 2 in steps of 0.1, and returns the most of the four cases any of
/// them answers as `want` does.
pub fn bestScore(want: [4]bool) usize {
    var best: usize = 0;
    for (0..41) |i| for (0..41) |j| for (0..41) |k| {
        const n: Neuron = .{ .weights = .{ tenths(i), tenths(j) }, .bias = tenths(k) };
        var right: usize = 0;
        for (cases, want) |case, answer| {
            if (n.fires(case) == answer) right += 1;
        }
        best = @max(best, right);
    };
    return best;
}

fn tenths(i: usize) f32 {
    return @as(f32, @floatFromInt(i)) / 10 - 2;
}
// #endregion search

// #region test
test "a dot product by hand" {
    // 0.5 × 1 + (-1) × 2 = -1.5
    try std.testing.expectEqual(-1.5, dot(&.{ 1, 2 }, &.{ 0.5, -1 }));
}

test "the bias moves the point where a neuron says yes" {
    const both: Neuron = .{ .weights = .{ 1, 1 }, .bias = -1.5 };
    const either: Neuron = .{ .weights = .{ 1, 1 }, .bias = -0.5 };
    for (cases, [4]bool{ false, false, false, true }) |c, want| try std.testing.expectEqual(want, both.fires(c));
    for (cases, [4]bool{ false, true, true, true }) |c, want| try std.testing.expectEqual(want, either.fires(c));
}

test "no neuron can answer exactly one" {
    try std.testing.expectEqual(4, bestScore(.{ false, false, false, true }));
    try std.testing.expectEqual(3, bestScore(.{ false, true, true, false }));
}
// #endregion test
