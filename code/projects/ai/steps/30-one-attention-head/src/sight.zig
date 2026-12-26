//! A deeper network for colour photos: three stages of filters, each with a road past two of its layers.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Shape = graphs.Shape;

// #region sight
pub const Sight = struct {
    /// Three grids of filters for each stage, and then the weights and biases for the ten answers.
    params: []Grid,

    pub const photo: Shape = .{ .layers = 3, .high = 32, .wide = 32 };

    /// With `first` filters in the first stage, and twice as many in each one after it.
    pub fn init(arena: Allocator, random: std.Random, first: usize) !Sight {
        const params = try arena.alloc(Grid, 11);
        var before: usize = 3;
        for (0..3) |stage| {
            const count = first << @intCast(stage);
            params[3 * stage] = try filters(arena, random, count, before, 1);
            params[3 * stage + 1] = try filters(arena, random, count, count, 1);
            params[3 * stage + 2] = try filters(arena, random, count, count, 0.1); // so that the road counts most at first
            before = count;
        }
        params[9] = try .init(arena, before * 4 * 4, 10);
        params[10] = try .init(arena, 1, 10);
        for (params[9].values) |*w| w.* = random.floatNorm(f64) / @sqrt(@as(f64, @floatFromInt(params[9].rows)));
        return .{ .params = params };
    }

    fn filters(arena: Allocator, random: std.Random, count: usize, layers: usize, scale: f64) !Grid {
        const grid: Grid = try .init(arena, count, 9 * layers + 1);
        // relu throws away half of everything, so the weights are larger by the root of 2.
        const spread = scale * @sqrt(2 / @as(f64, @floatFromInt(9 * layers)));
        for (grid.values, 0..) |*w, i| w.* = if (i % grid.cols == grid.cols - 1) 0 else spread * random.floatNorm(f64);
        return grid;
    }

    pub fn forward(sight: Sight, graph: *Graph, inputs: Grid) !Id {
        var seen: [3]Id = undefined;
        return sight.look(graph, inputs, &seen);
    }

    /// The scores. `seen` gets the result of each stage: 16 x 16, 8 x 8 and 4 x 4 places.
    pub fn look(sight: Sight, graph: *Graph, inputs: Grid, seen: *[3]Id) !Id {
        // From 0 to 1 becomes -2 to 2, so that the middle is at 0.
        const middle: Grid = try .fixed(graph.arena, inputs.rows, inputs.cols);
        for (middle.values, inputs.values) |*out, v| out.* = 4 * v - 2;
        var x = try graph.leaf(middle);
        var shape = photo;
        for (seen, 0..) |*result, stage| {
            const own = sight.params[3 * stage ..][0..3];
            x = try graph.relu(try graph.slide(x, try graph.leaf(own[0]), shape, 1));
            shape.layers = own[0].rows;
            x = try graph.pool(x, shape);
            shape.high /= 2;
            shape.wide /= 2;
            const more = try graph.relu(try graph.slide(x, try graph.leaf(own[1]), shape, 1));
            x = try graph.add(x, try graph.slide(more, try graph.leaf(own[2]), shape, 1)); // out = x + f(x)
            result.* = x;
        }
        const scores = try graph.dot(try graph.relu(x), try graph.leaf(sight.params[9]));
        return graph.add(scores, try graph.leaf(sight.params[10]));
    }
};
// #endregion sight

// #region reach
/// From which row of the photo to which one a place in the result of a stage can see. It's the same for columns.
pub fn reach(stage: usize, place: usize) [2]usize {
    var from: isize = @intCast(place);
    var to: isize = from;
    for (0..stage + 1) |_| {
        // Backwards: two layers of filters, pooling, and one more layer of filters.
        from = 2 * (from - 2) - 1;
        to = 2 * (to + 2) + 1 + 1;
    }
    return .{ @intCast(@max(from, 0)), @intCast(@min(to, 31)) };
}
// #endregion reach

// #region test
test "three stages and ten scores, with slopes for every weight" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(25);
    const sight: Sight = try .init(arena.allocator(), prng.random(), 2);
    const inputs: Grid = try .fixed(arena.allocator(), 3, 3072);
    for (inputs.values) |*v| v.* = prng.random().float(f64);
    var graph: Graph = .{ .arena = arena.allocator() };
    var seen: [3]Id = undefined;
    const scores = try sight.look(&graph, inputs, &seen);
    try std.testing.expectEqual(30, graph.at(scores).values.len);
    for (seen, [_]usize{ 2 * 16 * 16, 4 * 8 * 8, 8 * 4 * 4 }) |id, size| try std.testing.expectEqual(size, graph.at(id).cols);
    graph.backward(try graph.cost(scores, &.{ 1, 5, 9 }));
    for (sight.params) |param| {
        var sum: f64 = 0;
        for (param.slopes) |slope| sum += @abs(slope);
        try std.testing.expect(sum > 0);
    }
}

test "a place sees as far as it should, and no further" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(26);
    const sight: Sight = try .init(arena.allocator(), prng.random(), 4);
    try std.testing.expectEqual([2]usize{ 11, 22 }, reach(0, 8));
    const inputs: Grid = try .fixed(arena.allocator(), 1, 3072);
    for (inputs.values) |*v| v.* = prng.random().float(f64);
    // What's at the place 8, 8 of the first stage, before and after the photo changes outside of the reach.
    var found: [2][4]f64 = undefined;
    for (&found) |*out| {
        var graph: Graph = .{ .arena = arena.allocator() };
        var seen: [3]Id = undefined;
        _ = try sight.look(&graph, inputs, &seen);
        for (out, 0..) |*v, layer| v.* = graph.at(seen[0]).values[256 * layer + 16 * 8 + 8];
        for (inputs.values, 0..) |*v, i| {
            const row = i % 1024 / 32;
            const column = i % 32;
            if (row < 11 or row > 22 or column < 11 or column > 22) v.* = prng.random().float(f64);
        }
    }
    try std.testing.expectEqual(found[0], found[1]);
}
// #endregion test
