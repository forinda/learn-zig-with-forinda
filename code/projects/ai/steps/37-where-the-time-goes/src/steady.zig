//! Two helpers for deeper networks: neurons that are switched off while learning, and layers whose numbers stay in range.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const networks = @import("network.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

// #region dropout
/// Switches off a part `off` of all numbers, drawn anew each time. The others get larger to make up for it. That needs no new
/// operation: it's a multiplication by a grid of zeros and `1 / (1 - off)`.
pub fn dropout(graph: *Graph, random: std.Random, a: Id, off: f64) !Id {
    const x = graph.at(a);
    const mask: Grid = try .init(graph.arena, x.rows, x.cols);
    for (mask.values) |*m| m.* = if (random.float(f64) < off) 0 else 1 / (1 - off);
    return graph.times(a, try graph.leaf(mask));
}
// #endregion dropout

// #region steady
pub const Steady = struct {
    /// For each layer: weights, biases, and how far each neuron stretches the levelled numbers.
    params: []Grid,
    level: bool,
    /// The part of the neurons that are off while learning.
    off: f64 = 0,

    /// `scale` makes all weights too large or too small on purpose.
    pub fn init(arena: Allocator, random: std.Random, sizes: []const usize, level: bool, scale: f64) !Steady {
        const layers = sizes.len - 1;
        const params = try arena.alloc(Grid, 3 * layers);
        const plain: networks.Network = try .init(arena, random, sizes);
        for (0..layers) |layer| {
            params[3 * layer] = plain.params[2 * layer];
            params[3 * layer + 1] = plain.params[2 * layer + 1];
            params[3 * layer + 2] = try .init(arena, 1, sizes[layer + 1]);
            for (params[3 * layer].values) |*w| w.* *= scale;
            @memset(params[3 * layer + 2].values, 1);
        }
        return .{ .params = params, .level = level };
    }

    /// The scores. With `random` the network is learning, and neurons are switched off. Without it, all of them are there.
    /// If there's room in `seen`, it gets the results of all hidden layers.
    pub fn forward(steady: Steady, graph: *Graph, inputs: Grid, random: ?std.Random, seen: []Id) !Id {
        var x = try graph.leaf(inputs);
        const layers = steady.params.len / 3;
        for (0..layers) |layer| {
            x = try graph.dot(x, try graph.leaf(steady.params[3 * layer]));
            if (layer + 1 == layers) return graph.add(x, try graph.leaf(steady.params[3 * layer + 1]));
            if (steady.level) x = try graph.times(try graph.level(x), try graph.leaf(steady.params[3 * layer + 2]));
            x = try graph.tanh(try graph.add(x, try graph.leaf(steady.params[3 * layer + 1])));
            if (random) |r| if (steady.off > 0) {
                x = try dropout(graph, r, x, steady.off);
            };
            if (layer < seen.len) seen[layer] = x;
        }
        unreachable;
    }
};
// #endregion steady

// #region test
test "dropout leaves the average as it was" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    var graph: Graph = .{ .arena = arena.allocator() };
    const ones: Grid = try .init(arena.allocator(), 100, 100);
    @memset(ones.values, 1);
    const out = graph.at(try dropout(&graph, prng.random(), try graph.leaf(ones), 0.2)).values;
    var off: f64 = 0;
    var mean: f64 = 0;
    for (out) |v| {
        if (v == 0) off += 1 else try std.testing.expectApproxEqAbs(@as(f64, 1.25), v, 1e-12);
        mean += v / 10_000;
    }
    try std.testing.expectApproxEqAbs(@as(f64, 2000), off, 160);
    try std.testing.expectApproxEqAbs(@as(f64, 1), mean, 0.02);
}

test "dropout does nothing when the network is used" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(2);
    var steady: Steady = try .init(arena.allocator(), prng.random(), &.{ 2, 16, 16, 2 }, true, 1);
    steady.off = 0.5;
    const inputs: Grid = try .init(arena.allocator(), 5, 2);
    for (inputs.values) |*x| x.* = prng.random().floatNorm(f64);
    var scores: [4][]f64 = undefined;
    for (&scores, [_]?std.Random{ null, null, prng.random(), prng.random() }) |*out, random| {
        var graph: Graph = .{ .arena = arena.allocator() };
        out.* = graph.at(try steady.forward(&graph, inputs, random, &.{})).values;
    }
    try std.testing.expectEqualSlices(f64, scores[0], scores[1]);
    try std.testing.expect(!std.mem.eql(f64, scores[2], scores[3])); // while learning, it's another network each time
}

test "levelled layers don't notice weights that are too large" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const inputs: Grid = try .init(arena.allocator(), 3, 2);
    @memcpy(inputs.values, &[_]f64{ 1, 2, -1, 0.5, 0.3, -2 });
    var last: [2][]f64 = undefined;
    for (&last, [_]f64{ 1, 30 }) |*out, scale| {
        var prng: std.Random.DefaultPrng = .init(3);
        const steady: Steady = try .init(arena.allocator(), prng.random(), &.{ 2, 8, 8, 2 }, true, scale);
        var graph: Graph = .{ .arena = arena.allocator() };
        var seen: [2]Id = undefined;
        _ = try steady.forward(&graph, inputs, null, &seen);
        out.* = graph.at(seen[1]).values;
    }
    for (last[0], last[1]) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-6);
}
// #endregion test
