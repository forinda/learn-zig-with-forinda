//! A network that slides small filters over a picture.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Shape = graphs.Shape;

// #region filters
pub const Filters = struct {
    /// The filters, then the weights and the biases for the ten answers.
    params: []Grid,

    pub const picture: Shape = .{ .high = 28, .wide = 28 };

    pub fn init(arena: Allocator, random: std.Random, count: usize) !Filters {
        const params = try arena.alloc(Grid, 3);
        params[0] = try .init(arena, count, 10);
        params[1] = try .init(arena, count * 13 * 13, 10);
        params[2] = try .init(arena, 1, 10);
        for (params[0].values, 0..) |*w, i| w.* = if (i % 10 == 9) 0 else random.floatNorm(f64) / 3;
        for (params[1].values) |*w| w.* = random.floatNorm(f64) / @sqrt(@as(f64, @floatFromInt(params[1].rows)));
        return .{ .params = params };
    }

    /// What the filters find: 28 x 28 pixels become 26 x 26 places for each filter, and then 13 x 13.
    pub fn found(filters: Filters, graph: *Graph, inputs: Grid) !Id {
        const count = filters.params[0].rows;
        const x = try graph.slide(try graph.leaf(inputs), try graph.leaf(filters.params[0]), picture, 0);
        return graph.pool(try graph.relu(x), Graph.after(picture, count, 0));
    }

    pub fn forward(filters: Filters, graph: *Graph, inputs: Grid) !Id {
        const x = try graph.dot(try filters.found(graph, inputs), try graph.leaf(filters.params[1]));
        return graph.add(x, try graph.leaf(filters.params[2]));
    }
};
// #endregion filters

// #region moved
/// The same picture, moved to the right and down by some pixels. What's left empty is paper.
pub fn moved(picture: []const u8, right: isize, down: isize) [784]u8 {
    var out: [784]u8 = @splat(0);
    for (&out, 0..) |*pixel, i| {
        const row = @as(isize, @intCast(i / 28)) - down;
        const column = @as(isize, @intCast(i % 28)) - right;
        if (row < 0 or row > 27 or column < 0 or column > 27) continue;
        pixel.* = picture[@intCast(28 * row + column)];
    }
    return out;
}
// #endregion moved

// #region test
test "80 weights for eight filters, and 13,610 in all" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const filters: Filters = try .init(arena.allocator(), prng.random(), 8);
    var sum: usize = 0;
    for (filters.params) |param| sum += param.values.len;
    try std.testing.expectEqual(80, filters.params[0].values.len);
    try std.testing.expectEqual(13_610, sum);
}

test "if the picture moves, what the filters find moves too" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(2);
    const filters: Filters = try .init(arena.allocator(), prng.random(), 3);
    var ink: [784]u8 = @splat(0);
    for (0..60) |_| ink[28 * prng.random().intRangeLessThan(usize, 5, 20) + prng.random().intRangeLessThan(usize, 5, 20)] = prng.random().int(u8);
    var found: [2][]f64 = undefined;
    for (&found, [_][784]u8{ ink, moved(&ink, 2, 4) }) |*out, picture| {
        const inputs: Grid = try .fixed(arena.allocator(), 1, 784);
        for (inputs.values, picture) |*x, pixel| x.* = @as(f64, @floatFromInt(pixel)) / 255;
        var graph: Graph = .{ .arena = arena.allocator() };
        out.* = graph.at(try filters.found(&graph, inputs)).values;
    }
    // 2 pixels to the right and 4 down: after pooling, that's one place to the right and two down.
    for (0..3) |f| for (0..11) |row| for (0..12) |column| {
        const from = 169 * f + 13 * row + column;
        try std.testing.expectApproxEqAbs(found[0][from], found[1][from + 2 * 13 + 1], 1e-12);
    };
}
// #endregion test
