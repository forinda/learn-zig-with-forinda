//! A layer: many neurons reading the same inputs, their weights side by side in a matrix.
//! Forward it adds up; backward it finds each weight's share of a mistake.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Matrix = @import("matrix.zig").Matrix;

// #region layer
pub const Layer = struct {
    weights: Matrix, // a row for each input, a column for each neuron
    biases: []f32, // one for each neuron
    weight_slopes: Matrix, // the loss's slope for each weight, added up since the last `descend`
    bias_slopes: []f32,

    /// Random weights, small enough that a neuron's sum starts about as large as one input. With equal weights every
    /// neuron would learn the same thing.
    pub fn init(arena: Allocator, random: std.Random, inputs: usize, neurons: usize) !Layer {
        const weights: Matrix = try .init(arena, inputs, neurons);
        const spread = 1 / @sqrt(@as(f32, @floatFromInt(inputs)));
        for (weights.data) |*w| w.* = spread * random.floatNorm(f32);
        const biases = try arena.alloc(f32, 2 * neurons);
        @memset(biases, 0);
        return .{
            .weights = weights,
            .biases = biases[0..neurons],
            .weight_slopes = try .init(arena, inputs, neurons),
            .bias_slopes = biases[neurons..],
        };
    }
    // #endregion layer

    /// Every neuron's sum at once: `sums` = `inputs` × weights + biases.
    pub fn forward(l: Layer, inputs: []const f32, sums: []f32) void {
        std.debug.assert(inputs.len == l.weights.rows and sums.len == l.weights.cols);
        @memcpy(sums, l.biases);
        for (inputs, 0..) |x, i| {
            for (sums, l.weights.row(i)) |*sum, w| sum.* += x * w;
        }
    }

    // #region backward
    /// Given the loss's slope for each sum, adds the slope for each weight and bias, and works out the one for each
    /// input, which is where the layer before continues.
    pub fn backward(l: Layer, inputs: []const f32, sum_slopes: []const f32, input_slopes: []f32) void {
        for (l.bias_slopes, sum_slopes) |*b, s| b.* += s;
        for (inputs, input_slopes, 0..) |x, *input_slope, i| {
            var total: f32 = 0;
            for (l.weight_slopes.row(i), l.weights.row(i), sum_slopes) |*slope, w, s| {
                slope.* += s * x;
                total += s * w;
            }
            input_slope.* = total;
        }
    }
    // #endregion backward

    // #region descend
    /// One step downhill for every weight and bias, then the slopes start again from 0.
    pub fn descend(l: Layer, rate: f32) void {
        for (l.weights.data, l.weight_slopes.data) |*w, s| w.* -= rate * s;
        for (l.biases, l.bias_slopes) |*b, s| b.* -= rate * s;
        @memset(l.weight_slopes.data, 0);
        @memset(l.bias_slopes, 0);
    }
    // #endregion descend
};

// #region test
test "three neurons at once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const layer: Layer = try .init(arena.allocator(), prng.random(), 2, 3);
    @memcpy(layer.weights.data, &[_]f32{ 0.5, 1, 0, -1, 0, 2 });
    var sums: [3]f32 = undefined;
    layer.forward(&.{ 1, 2 }, &sums);
    try std.testing.expectEqualSlices(f32, &.{ -1.5, 1, 4 }, &sums);
}
// #endregion test
