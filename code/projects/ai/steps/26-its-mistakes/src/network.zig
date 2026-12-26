//! A network of any depth, on top of the graph. There isn't a single slope in this file.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

// #region network
pub const Network = struct {
    /// The weights and the biases of each layer, in turns.
    params: []Grid,

    /// `sizes`: the number of inputs, then the neurons of each layer. The last ones are the scores.
    pub fn init(arena: Allocator, random: std.Random, sizes: []const usize) !Network {
        const params = try arena.alloc(Grid, 2 * (sizes.len - 1));
        for (sizes[0 .. sizes.len - 1], sizes[1..], 0..) |from, to, layer| {
            params[2 * layer] = try .init(arena, from, to);
            params[2 * layer + 1] = try .init(arena, 1, to);
            const spread = 1 / @sqrt(@as(f64, @floatFromInt(from)));
            for (params[2 * layer].values) |*w| w.* = spread * random.floatNorm(f64);
        }
        return .{ .params = params };
    }

    /// The scores, a row for each row of inputs.
    pub fn forward(network: Network, graph: *Graph, inputs: Grid) !Id {
        var x = try graph.leaf(inputs);
        const layers = network.params.len / 2;
        for (0..layers) |layer| {
            const weights = try graph.leaf(network.params[2 * layer]);
            const biases = try graph.leaf(network.params[2 * layer + 1]);
            x = try graph.add(try graph.dot(x, weights), biases);
            if (layer + 1 < layers) x = try graph.tanh(x);
        }
        return x;
    }

    /// One step downhill. Then all slopes start at 0 again.
    pub fn step(network: Network, rate: f64) void {
        for (network.params) |param| {
            for (param.values, param.slopes) |*value, slope| value.* -= rate * slope;
            @memset(param.slopes, 0);
        }
    }

    /// Learns once from all rows, and returns the loss from before. `scratch` holds the graph, and is empty again afterwards.
    pub fn learn(network: Network, scratch: *std.heap.ArenaAllocator, inputs: Grid, answers: []const usize, rate: f64) !f64 {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const loss = try graph.cost(try network.forward(&graph, inputs), answers);
        graph.backward(loss);
        network.step(rate);
        return graph.at(loss).values[0];
    }

    /// The probability of answer 1, for each row.
    pub fn chances(network: Network, arena: Allocator, inputs: Grid) ![]f64 {
        var graph: Graph = .{ .arena = arena };
        const scores = graph.at(try network.forward(&graph, inputs));
        const out = try arena.alloc(f64, inputs.rows);
        for (out, 0..) |*chance, r| chance.* = graphs.share(scores.values[r * scores.cols ..][0..scores.cols], 1);
        return out;
    }
};
// #endregion network

// #region rings
/// Points in the middle (0), and in a ring around them (1).
pub fn rings(random: std.Random, inputs: Grid, answers: []usize) void {
    for (answers, 0..) |*answer, i| {
        answer.* = i % 2;
        const turn = std.math.tau * random.float(f64);
        const far = (if (answer.* == 1) @as(f64, 1.6) else 0.6 * random.float(f64)) + 0.15 * random.floatNorm(f64);
        inputs.values[2 * i] = far * @cos(turn);
        inputs.values[2 * i + 1] = far * @sin(turn);
    }
}
// #endregion rings

// #region test
test "three layers find a ring" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(4);
    const network: Network = try .init(arena.allocator(), prng.random(), &.{ 2, 8, 8, 2 });
    const inputs: Grid = try .init(arena.allocator(), 100, 2);
    var answers: [100]usize = undefined;
    rings(prng.random(), inputs, &answers);
    const before = try network.learn(&scratch, inputs, &answers, 0.5);
    var after: f64 = 0;
    for (0..300) |_| after = try network.learn(&scratch, inputs, &answers, 0.5);
    try std.testing.expect(before > 0.5);
    try std.testing.expect(after < 0.05);
    for (try network.chances(arena.allocator(), inputs), answers) |chance, answer| {
        try std.testing.expectEqual(answer == 1, chance > 0.5);
    }
}
// #endregion test
