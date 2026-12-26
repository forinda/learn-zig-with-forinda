//! Writes down every operation while it calculates, and then finds all slopes by itself, from the end back to the start.

const std = @import("std");
const Allocator = std.mem.Allocator;

// #region grid
/// Numbers in rows and columns, with a slope for each. A single number has one row and one column.
/// Inputs that nobody changes can do without slopes: then `slopes` is empty.
pub const Grid = struct {
    rows: usize,
    cols: usize,
    values: []f64,
    slopes: []f64,

    pub fn init(arena: Allocator, rows: usize, cols: usize) !Grid {
        const both = try arena.alloc(f64, 2 * rows * cols);
        @memset(both, 0);
        return .{ .rows = rows, .cols = cols, .values = both[0 .. rows * cols], .slopes = both[rows * cols ..] };
    }

    /// Without slopes, for the inputs of a `dot`.
    pub fn fixed(arena: Allocator, rows: usize, cols: usize) !Grid {
        const values = try arena.alloc(f64, rows * cols);
        @memset(values, 0);
        return .{ .rows = rows, .cols = cols, .values = values, .slopes = &.{} };
    }
};
// #endregion grid

// #region graph
/// The place of a result in the graph.
pub const Id = enum(usize) { _ };

/// What was calculated, and from which results.
const Op = union(enum) {
    leaf, // nothing: an input or a weight
    add: [2]Id,
    times: [2]Id,
    dot: [2]Id,
    tanh: Id,
    relu: Id,
    mean: Id,
    level: Id,
    cost: struct { scores: Id, answers: []const usize },
};

pub const Graph = struct {
    arena: Allocator,
    nodes: std.ArrayList(struct { grid: Grid, op: Op }) = .empty,

    pub fn at(graph: *const Graph, id: Id) Grid {
        return graph.nodes.items[@backingInt(id)].grid;
    }

    /// Puts an input or a weight into the graph. It isn't copied: the slopes end up in the grid that you passed.
    pub fn leaf(graph: *Graph, grid: Grid) !Id {
        try graph.nodes.append(graph.arena, .{ .grid = grid, .op = .leaf });
        return @fromBackingInt(@intCast(graph.nodes.items.len - 1));
    }

    /// A fixed number.
    pub fn number(graph: *Graph, value: f64) !Id {
        const grid: Grid = try .init(graph.arena, 1, 1);
        grid.values[0] = value;
        return graph.leaf(grid);
    }

    /// An empty result, with a note on where it comes from.
    fn new(graph: *Graph, rows: usize, cols: usize, op: Op) !Id {
        try graph.nodes.append(graph.arena, .{ .grid = try .init(graph.arena, rows, cols), .op = op });
        return @fromBackingInt(@intCast(graph.nodes.items.len - 1));
    }
    // #endregion graph

    // #region forward
    /// Number by number. If `b` has a single row, it's added to each row of `a`.
    pub fn add(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.cols == y.cols and (x.rows == y.rows or y.rows == 1));
        const id = try graph.new(x.rows, x.cols, .{ .add = .{ a, b } });
        for (graph.at(id).values, x.values, 0..) |*out, v, i| out.* = v + y.values[i % y.values.len];
        return id;
    }

    /// Number by number, and `b` may have a single row here too.
    pub fn times(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.cols == y.cols and (x.rows == y.rows or y.rows == 1));
        const id = try graph.new(x.rows, x.cols, .{ .times = .{ a, b } });
        for (graph.at(id).values, x.values, 0..) |*out, v, i| out.* = v * y.values[i % y.values.len];
        return id;
    }

    /// Row by column: a whole layer at once, for all examples.
    pub fn dot(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.cols == y.rows);
        const id = try graph.new(x.rows, y.cols, .{ .dot = .{ a, b } });
        const out = graph.at(id).values;
        for (0..x.rows) |r| for (0..x.cols) |k| {
            const v = x.values[r * x.cols + k];
            if (v == 0) continue; // four of five pixels are empty
            for (out[r * y.cols ..][0..y.cols], y.values[k * y.cols ..][0..y.cols]) |*sum, w| sum.* += v * w;
        };
        return id;
    }

    pub fn tanh(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .tanh = a });
        for (graph.at(id).values, x.values) |*out, v| out.* = std.math.tanh(v);
        return id;
    }

    /// Everything below 0 becomes 0.
    pub fn relu(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .relu = a });
        for (graph.at(id).values, x.values) |*out, v| out.* = @max(0, v);
        return id;
    }

    /// The average of all numbers.
    pub fn mean(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(1, 1, .{ .mean = a });
        for (x.values) |v| graph.at(id).values[0] += v / @as(f64, @floatFromInt(x.values.len));
        return id;
    }

    // #region level
    /// Moves each row to the mean 0 and the standard deviation 1.
    pub fn level(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .level = a });
        for (0..x.rows) |r| {
            const row = x.values[r * x.cols ..][0..x.cols];
            const middle, const spread = usual(row);
            for (graph.at(id).values[r * x.cols ..][0..x.cols], row) |*out, v| out.* = (v - middle) / spread;
        }
        return id;
    }
    // #endregion level

    /// Softmax, and then the average of -ln p. Each row has the scores of one example, and `answers` says which one is right.
    pub fn cost(graph: *Graph, scores: Id, answers: []const usize) !Id {
        const x = graph.at(scores);
        std.debug.assert(x.rows == answers.len);
        const id = try graph.new(1, 1, .{ .cost = .{ .scores = scores, .answers = answers } });
        for (answers, 0..) |answer, r| {
            const row = x.values[r * x.cols ..][0..x.cols];
            graph.at(id).values[0] -= @log(share(row, answer)) / @as(f64, @floatFromInt(x.rows));
        }
        return id;
    }
    // #endregion forward

    // #region backward
    /// From the last result back to the first. When a node's turn comes, all that use it have already added their share.
    pub fn backward(graph: *Graph, last: Id) void {
        graph.at(last).slopes[0] = 1;
        var i = @backingInt(last) + 1;
        while (i > 0) {
            i -= 1;
            const node = graph.nodes.items[i];
            const out = node.grid;
            switch (node.op) {
                .leaf => {},
                .add => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (out.slopes, x.slopes, 0..) |s, *a, k| {
                        a.* += s;
                        y.slopes[k % y.slopes.len] += s;
                    }
                },
                .times => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (out.slopes, 0..) |s, k| {
                        const other = k % y.values.len;
                        x.slopes[k] += s * y.values[other];
                        y.slopes[other] += s * x.values[k];
                    }
                },
                // #region dot-back
                .dot => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (0..x.rows) |r| for (0..x.cols) |k| {
                        const v = x.values[r * x.cols + k];
                        const s = out.slopes[r * y.cols ..][0..y.cols];
                        if (v != 0) for (y.slopes[k * y.cols ..][0..y.cols], s) |*slope, one| {
                            slope.* += one * v;
                        };
                        if (x.slopes.len > 0) for (y.values[k * y.cols ..][0..y.cols], s) |w, one| {
                            x.slopes[r * x.cols + k] += one * w;
                        };
                    };
                },
                // #endregion dot-back
                .tanh => |of| for (graph.at(of).slopes, out.slopes, out.values) |*a, s, v| {
                    a.* += s * (1 - v * v);
                },
                .relu => |of| for (graph.at(of).slopes, out.slopes, out.values) |*a, s, v| {
                    if (v > 0) a.* += s;
                },
                .mean => |of| {
                    const x = graph.at(of);
                    for (x.slopes) |*a| a.* += out.slopes[0] / @as(f64, @floatFromInt(x.slopes.len));
                },
                // #region level-back
                .level => |of| {
                    const x = graph.at(of);
                    for (0..x.rows) |r| {
                        const from = r * x.cols;
                        const count: f64 = @floatFromInt(x.cols);
                        _, const spread = usual(x.values[from..][0..x.cols]);
                        // Moving all numbers together changes nothing, and neither does stretching them. So those two parts of the
                        // slopes are taken away.
                        var together: f64 = 0;
                        var stretch: f64 = 0;
                        for (out.slopes[from..][0..x.cols], out.values[from..][0..x.cols]) |s, v| {
                            together += s / count;
                            stretch += s * v / count;
                        }
                        for (x.slopes[from..][0..x.cols], out.slopes[from..][0..x.cols], out.values[from..][0..x.cols]) |*a, s, v| {
                            a.* += (s - together - stretch * v) / spread;
                        }
                    }
                },
                // #endregion level-back
                .cost => |of| {
                    const x = graph.at(of.scores);
                    for (of.answers, 0..) |answer, r| {
                        const row = x.values[r * x.cols ..][0..x.cols];
                        for (x.slopes[r * x.cols ..][0..x.cols], 0..) |*a, c| {
                            const truth: f64 = if (c == answer) 1 else 0;
                            a.* += out.slopes[0] * (share(row, c) - truth) / @as(f64, @floatFromInt(x.rows));
                        }
                    }
                },
            }
        }
    }
    // #endregion backward
};

/// The mean and the standard deviation of a row. The tiny bit is for rows whose numbers are all the same.
fn usual(row: []const f64) [2]f64 {
    const count: f64 = @floatFromInt(row.len);
    var middle: f64 = 0;
    for (row) |v| middle += v / count;
    var square: f64 = 1e-10;
    for (row) |v| square += (v - middle) * (v - middle) / count;
    return .{ middle, @sqrt(square) };
}

/// Softmax for one of the scores.
pub fn share(scores: []const f64, which: usize) f64 {
    var sum: f64 = 0;
    for (scores) |score| sum += @exp(score - scores[which]);
    return 1 / sum;
}

// #region test
test "one neuron, with the numbers worked out by hand" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const x = try graph.number(2);
    const w = try graph.number(0.5);
    const b = try graph.number(-0.4);
    const a = try graph.tanh(try graph.add(try graph.times(w, x), b));
    const off = try graph.add(a, try graph.number(-1));
    const loss = try graph.times(off, off);
    graph.backward(loss);
    try std.testing.expectApproxEqAbs(@as(f64, 0.214), graph.at(loss).values[0], 1e-3);
    try std.testing.expectApproxEqAbs(@as(f64, -1.318), graph.at(w).slopes[0], 1e-3);
    try std.testing.expectApproxEqAbs(@as(f64, -0.659), graph.at(b).slopes[0], 1e-3);
}

test "a number that's used twice collects both slopes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const x = try graph.number(3);
    const y = try graph.add(try graph.times(x, x), x); // x² + x
    graph.backward(y);
    try std.testing.expectEqual(12, graph.at(y).values[0]);
    try std.testing.expectEqual(7, graph.at(x).slopes[0]); // 2x + 1
}

test "every row ends up at the mean 0 and the deviation 1" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const grid: Grid = try .init(arena.allocator(), 2, 4);
    @memcpy(grid.values, &[_]f64{ 1, 2, 3, 6, 100, 200, 300, 600 });
    const level = graph.at(try graph.level(try graph.leaf(grid)));
    // The second row is the first one times 100, and after that you can't tell them apart.
    for (level.values[0..4], level.values[4..]) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-9);
    const middle, const spread = usual(level.values[0..4]);
    try std.testing.expectApproxEqAbs(@as(f64, 0), middle, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 1), spread, 1e-9);
}

test "inputs without slopes change nothing for the weights" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var found: [2][]f64 = undefined;
    for (&found, [_]bool{ false, true }) |*slopes, fixed| {
        const inputs: Grid = if (fixed) try .fixed(arena.allocator(), 2, 3) else try .init(arena.allocator(), 2, 3);
        @memcpy(inputs.values, &[_]f64{ 0, 0.5, 1, 0, 0, -2 });
        const weights: Grid = try .init(arena.allocator(), 3, 2);
        @memcpy(weights.values, &[_]f64{ 1, 2, 3, 4, 5, 6 });
        var graph: Graph = .{ .arena = arena.allocator() };
        graph.backward(try graph.cost(try graph.dot(try graph.leaf(inputs), try graph.leaf(weights)), &.{ 0, 1 }));
        slopes.* = weights.slopes;
    }
    try std.testing.expectEqualSlices(f64, found[0], found[1]);
}

/// Something of everything: two layers with both bends, and a loss made of two parts.
fn mixture(graph: *Graph, x: Grid, w: Grid, b: Grid, v: Grid) !Id {
    const inputs = try graph.leaf(x);
    const hidden = try graph.tanh(try graph.add(try graph.dot(inputs, try graph.leaf(w)), try graph.leaf(b)));
    const scaled = try graph.times(try graph.level(hidden), try graph.leaf(b));
    const scores = try graph.dot(try graph.relu(scaled), try graph.leaf(v));
    return graph.add(try graph.cost(scores, &.{ 0, 1, 1 }), try graph.mean(try graph.times(hidden, hidden)));
}

test "every slope agrees with the measured one" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(3);
    const grids = [_]Grid{
        try .init(arena.allocator(), 3, 2),
        try .init(arena.allocator(), 2, 4),
        try .init(arena.allocator(), 1, 4),
        try .init(arena.allocator(), 4, 2),
    };
    for (grids) |grid| for (grid.values) |*value| {
        value.* = prng.random().floatNorm(f64);
    };
    var graph: Graph = .{ .arena = arena.allocator() };
    graph.backward(try mixture(&graph, grids[0], grids[1], grids[2], grids[3]));
    const h = 1e-5;
    for (grids) |grid| for (grid.values, grid.slopes) |*value, slope| {
        const before = value.*;
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ before + h, before - h }) |*side, moved| {
            value.* = moved;
            var again: Graph = .{ .arena = arena.allocator() };
            side.* = again.at(try mixture(&again, grids[0], grids[1], grids[2], grids[3])).values[0];
        }
        value.* = before;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / (2 * h), slope, 1e-7);
    };
}
// #endregion test
