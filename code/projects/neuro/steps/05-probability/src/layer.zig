//! A layer: many neurons reading the same inputs, their weights side by side in a matrix.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Matrix = @import("matrix.zig").Matrix;

// #region layer
pub const Layer = struct {
    weights: Matrix, // a row for each input, a column for each neuron
    biases: []f32, // one for each neuron

    pub fn init(arena: Allocator, inputs: usize, neurons: usize) !Layer {
        const biases = try arena.alloc(f32, neurons);
        @memset(biases, 0);
        return .{ .weights = try .init(arena, inputs, neurons), .biases = biases };
    }

    /// Every neuron's sum at once: `sums` = `inputs` × weights + biases.
    pub fn forward(l: Layer, inputs: []const f32, sums: []f32) void {
        std.debug.assert(inputs.len == l.weights.rows and sums.len == l.weights.cols);
        @memcpy(sums, l.biases);
        for (inputs, 0..) |x, i| {
            for (sums, l.weights.row(i)) |*sum, w| sum.* += x * w;
        }
    }
};
// #endregion layer

// #region relu
/// The bend: numbers below 0 become 0, the rest stay.
pub fn relu(values: []f32) void {
    for (values) |*v| v.* = @max(v.*, 0);
}
// #endregion relu

// #region xor
/// "Exactly one of the two", from two layers with weights chosen by hand.
pub fn exactlyOne(arena: Allocator, a: f32, b: f32) !f32 {
    const hidden: Layer = try .init(arena, 2, 2);
    @memcpy(hidden.weights.data, &[_]f32{ 1, 1, 1, 1 }); // both neurons add a and b
    @memcpy(hidden.biases, &[_]f32{ 0, -1 }); // the second only counts past 1
    const output: Layer = try .init(arena, 2, 1);
    @memcpy(output.weights.data, &[_]f32{ 1, -2 }); // the first, minus twice the second

    var between: [2]f32 = undefined;
    hidden.forward(&.{ a, b }, &between);
    relu(&between);
    var answer: [1]f32 = undefined;
    output.forward(&between, &answer);
    return answer[0];
}
// #endregion xor

// #region test
test "three neurons at once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const layer: Layer = try .init(arena.allocator(), 2, 3);
    @memcpy(layer.weights.data, &[_]f32{ 0.5, 1, 0, -1, 0, 2 });
    var sums: [3]f32 = undefined;
    layer.forward(&.{ 1, 2 }, &sums);
    try std.testing.expectEqualSlices(f32, &.{ -1.5, 1, 4 }, &sums);
}

test "two layers answer what one neuron can't" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqual(0, try exactlyOne(a, 0, 0));
    try std.testing.expectEqual(1, try exactlyOne(a, 0, 1));
    try std.testing.expectEqual(1, try exactlyOne(a, 1, 0));
    try std.testing.expectEqual(0, try exactlyOne(a, 1, 1));
}
// #endregion test
