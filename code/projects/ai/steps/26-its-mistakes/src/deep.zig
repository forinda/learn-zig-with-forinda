//! Networks with very many layers, and a road past each of them.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

// #region deep
pub const Deep = struct {
    /// Weights and biases in turns: one layer in, then all the middle ones, which are equally wide, and one out.
    params: []Grid,
    /// With the road, each middle layer only adds something to what comes in.
    road: bool,

    pub fn init(arena: Allocator, random: std.Random, inputs: usize, wide: usize, layers: usize, outputs: usize, road: bool) !Deep {
        const params = try arena.alloc(Grid, 2 * (layers + 2));
        for (0..layers + 2) |layer| {
            const from = if (layer == 0) inputs else wide;
            const to = if (layer == layers + 1) outputs else wide;
            params[2 * layer] = try .init(arena, from, to);
            params[2 * layer + 1] = try .init(arena, 1, to);
            for (params[2 * layer].values) |*w| w.* = random.floatNorm(f64) / @sqrt(@as(f64, @floatFromInt(from)));
        }
        return .{ .params = params, .road = road };
    }

    /// The scores. `seen` gets the place of the result of each middle layer, as far as there's room.
    pub fn forward(deep: Deep, graph: *Graph, inputs: Grid, seen: []Id) !Id {
        const last = deep.params.len / 2 - 1;
        var x = try graph.tanh(try deep.through(graph, try graph.leaf(inputs), 0));
        for (1..last) |i| {
            const more = try graph.tanh(try deep.through(graph, x, i));
            x = if (deep.road) try graph.add(x, more) else more;
            if (i <= seen.len) seen[i - 1] = x;
        }
        return deep.through(graph, x, last);
    }

    fn through(deep: Deep, graph: *Graph, x: Id, i: usize) !Id {
        return graph.add(try graph.dot(x, try graph.leaf(deep.params[2 * i])), try graph.leaf(deep.params[2 * i + 1]));
    }
};
// #endregion deep

// #region size
/// How large the slopes of a grid are: the root of their average square.
pub fn size(grid: Grid) f64 {
    var sum: f64 = 0;
    for (grid.slopes) |s| sum += s * s;
    return @sqrt(sum / @as(f64, @floatFromInt(grid.slopes.len)));
}
// #endregion size

// #region spirals
/// Two arms that wind around each other.
pub fn spirals(random: std.Random, inputs: Grid, answers: []usize) void {
    for (answers, 0..) |*answer, i| {
        answer.* = i % 2;
        const along = random.float(f64);
        const turn = 1.5 * std.math.tau * @sqrt(along) + std.math.pi * @as(f64, @floatFromInt(i % 2));
        const far = 0.2 + 1.8 * @sqrt(along);
        inputs.values[2 * i] = far * @cos(turn) + 0.04 * random.floatNorm(f64);
        inputs.values[2 * i + 1] = far * @sin(turn) + 0.04 * random.floatNorm(f64);
    }
}
// #endregion spirals

// #region test
test "layers whose weights are all 0 change nothing, if there's a road" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const deep: Deep = try .init(arena.allocator(), prng.random(), 2, 8, 30, 2, true);
    for (deep.params[2 .. deep.params.len - 2]) |param| @memset(param.values, 0);
    // The same network without all the layers in between.
    const short: Deep = .{ .params = try std.mem.concat(arena.allocator(), Grid, &.{ deep.params[0..2], deep.params[deep.params.len - 2 ..] }), .road = true };
    const inputs: Grid = try .init(arena.allocator(), 4, 2);
    for (inputs.values) |*x| x.* = prng.random().floatNorm(f64);
    var graph: Graph = .{ .arena = arena.allocator() };
    const a = graph.at(try deep.forward(&graph, inputs, &.{}));
    const b = graph.at(try short.forward(&graph, inputs, &.{}));
    try std.testing.expectEqualSlices(f64, b.values, a.values);
}

test "with the road, the slope still arrives at the first of 20 layers" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const inputs: Grid = try .init(arena.allocator(), 50, 2);
    var answers: [50]usize = undefined;
    var shares: [2]f64 = undefined;
    for (&shares, [_]bool{ false, true }) |*share, road| {
        var prng: std.Random.DefaultPrng = .init(2);
        spirals(prng.random(), inputs, &answers);
        const deep: Deep = try .init(arena.allocator(), prng.random(), 2, 16, 20, 2, road);
        var graph: Graph = .{ .arena = arena.allocator() };
        var seen: [20]Id = undefined;
        graph.backward(try graph.cost(try deep.forward(&graph, inputs, &seen), &answers));
        share.* = size(graph.at(seen[0])) / size(graph.at(seen[19]));
    }
    try std.testing.expect(shares[0] < 0.2);
    try std.testing.expect(shares[1] > 1);
}
// #endregion test
