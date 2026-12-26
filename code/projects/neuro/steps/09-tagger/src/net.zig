//! A network of two layers with a bend between them, that learns from examples.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Layer = @import("layer.zig").Layer;
const probability = @import("probability.zig");

// #region net
pub const Net = struct {
    hidden: Layer,
    output: Layer,
    between: []f32, // the hidden layer's values, after the bend
    between_slopes: []f32,
    answer: []f32, // a probability for each answer
    answer_slopes: []f32,

    pub fn init(arena: Allocator, random: std.Random, inputs: usize, neurons: usize, answers: usize) !Net {
        return .{
            .hidden = try .init(arena, random, inputs, neurons),
            .output = try .init(arena, random, neurons, answers),
            .between = try arena.alloc(f32, neurons),
            .between_slopes = try arena.alloc(f32, neurons),
            .answer = try arena.alloc(f32, answers),
            .answer_slopes = try arena.alloc(f32, answers),
        };
    }

    /// The probability of each answer. The slice is the net's own, and the next call overwrites it.
    pub fn forward(n: Net, inputs: []const f32) []const f32 {
        n.hidden.forward(inputs, n.between);
        for (n.between) |*v| v.* = std.math.tanh(v.*);
        n.output.forward(n.between, n.answer);
        probability.softmax(n.answer);
        return n.answer;
    }
    // #endregion net

    // #region backward
    /// After `forward` on the same inputs: adds every weight's slope, and gives the slope for each input.
    pub fn backward(n: Net, inputs: []const f32, right: usize, input_slopes: []f32) void {
        @memcpy(n.answer_slopes, n.answer);
        n.answer_slopes[right] -= 1; // softmax and the loss together: probability - target
        n.output.backward(n.between, n.answer_slopes, n.between_slopes);
        for (n.between_slopes, n.between) |*s, v| s.* *= 1 - v * v; // tanh's own slope
        n.hidden.backward(inputs, n.between_slopes, input_slopes);
    }

    pub fn descend(n: Net, rate: f32) void {
        n.hidden.descend(rate);
        n.output.descend(rate);
    }
    // #endregion backward
};

// #region gradient-check
/// The largest difference between a weight's slope from `backward` and the same slope measured by moving the weight.
fn worstSlope(n: Net, inputs: []const f32, right: usize, unused: []f32) f32 {
    _ = n.forward(inputs);
    n.backward(inputs, right, unused);
    const h = 0.01;
    var worst: f32 = 0;
    for ([_]Layer{ n.hidden, n.output }) |layer| {
        for (layer.weights.data, layer.weight_slopes.data) |*w, slope| {
            const before = w.*;
            w.* = before + h;
            const up = probability.loss(n.forward(inputs), right);
            w.* = before - h;
            const down = probability.loss(n.forward(inputs), right);
            w.* = before;
            worst = @max(worst, @abs((up - down) / (2 * h) - slope));
        }
    }
    return worst;
}

test "backward agrees with moving each weight" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const net: Net = try .init(arena.allocator(), prng.random(), 3, 5, 4);
    var unused: [3]f32 = undefined;
    try std.testing.expect(worstSlope(net, &.{ 0.5, -1, 2 }, 2, &unused) < 0.001);
}
// #endregion gradient-check

// #region xor
pub const cases = [4][2]f32{ .{ 0, 0 }, .{ 0, 1 }, .{ 1, 0 }, .{ 1, 1 } };
pub const exactly_one = [4]usize{ 0, 1, 1, 0 };

/// One pass over the four cases, then one step downhill. Returns the mean loss.
pub fn learnCases(net: Net, rate: f32) f32 {
    var total: f32 = 0;
    var unused: [2]f32 = undefined;
    for (&cases, exactly_one) |*case, right| {
        total += probability.loss(net.forward(case), right);
        net.backward(case, right, &unused);
    }
    net.descend(rate);
    return total / cases.len;
}

test "a net finds the weights for exactly one by itself" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const net: Net = try .init(arena.allocator(), prng.random(), 2, 8, 2);
    for (0..2000) |_| _ = learnCases(net, 0.1);
    for (&cases, exactly_one) |*case, right| try std.testing.expect(net.forward(case)[right] > 0.9);
}
// #endregion xor
