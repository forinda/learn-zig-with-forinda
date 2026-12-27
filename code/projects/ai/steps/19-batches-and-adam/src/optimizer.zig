//! Small batches of examples, and better ways to walk downhill than straight along the slope.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Network = @import("network.zig").Network;

// #region batches
/// Deals out all rows in small batches. When none are left, it shuffles them and starts again.
pub const Batches = struct {
    order: []usize,
    at: usize,
    inputs: Grid,
    answers: []usize,

    pub fn init(arena: Allocator, rows: usize, inputs: usize, size: usize) !Batches {
        const order = try arena.alloc(usize, rows);
        for (order, 0..) |*row, i| row.* = i;
        return .{ .order = order, .at = rows, .inputs = try .init(arena, size, inputs), .answers = try arena.alloc(usize, size) };
    }

    /// Fills `inputs` and `answers` with the next batch.
    pub fn next(batches: *Batches, random: std.Random, inputs: Grid, answers: []const usize) void {
        if (batches.at + batches.answers.len > batches.order.len) {
            // Fewer rows are left than fill a batch. Shuffling the whole order here would throw those rows away
            // and deal them no part in the round, which is not what dealing out all rows means: 10 rows in
            // batches of 4 dealt 8 and dropped 2, every round. They move to the front instead, the rest is
            // shuffled behind them, and the next batch finishes them off before any row comes round again.
            const left = batches.order.len - batches.at;
            std.mem.rotate(usize, batches.order, batches.at);
            random.shuffle(usize, batches.order[left..]);
            batches.at = 0;
        }
        for (batches.order[batches.at..][0..batches.answers.len], batches.answers, 0..) |row, *answer, i| {
            answer.* = answers[row];
            @memcpy(batches.inputs.values[i * inputs.cols ..][0..inputs.cols], inputs.values[row * inputs.cols ..][0..inputs.cols]);
        }
        batches.at += batches.answers.len;
    }
};
// #endregion batches

// #region optimizer
pub const Optimizer = struct {
    kind: enum { plain, momentum, adam },
    rate: f64,
    /// How much of the averages is kept from step to step.
    keep: f64 = 0.9,
    keep_squares: f64 = 0.999,
    /// For each weight: the average of its latest slopes, and of their squares.
    means: []f64,
    squares: []f64,
    count: f64 = 0,

    pub fn init(arena: Allocator, kind: @FieldType(Optimizer, "kind"), rate: f64, params: []const Grid) !Optimizer {
        var weights: usize = 0;
        for (params) |param| weights += param.values.len;
        const both = try arena.alloc(f64, 2 * weights);
        @memset(both, 0);
        return .{ .kind = kind, .rate = rate, .means = both[0..weights], .squares = both[weights..] };
    }

    /// One step. Then all slopes start at 0 again.
    pub fn step(optimizer: *Optimizer, params: []const Grid) void {
        optimizer.count += 1;
        var i: usize = 0;
        for (params) |param| {
            for (param.values, param.slopes) |*value, slope| {
                value.* -= optimizer.change(i, slope);
                i += 1;
            }
            @memset(param.slopes, 0);
        }
    }

    fn change(o: *Optimizer, i: usize, slope: f64) f64 {
        switch (o.kind) {
            .plain => return o.rate * slope,
            .momentum => {
                o.means[i] = o.keep * o.means[i] + slope; // a ball: it keeps most of its speed
                return o.rate * o.means[i];
            },
            .adam => {
                o.means[i] = o.keep * o.means[i] + (1 - o.keep) * slope;
                o.squares[i] = o.keep_squares * o.squares[i] + (1 - o.keep_squares) * slope * slope;
                // Both averages started at 0, so at first they're too small. This makes up for it.
                const mean = o.means[i] / (1 - std.math.pow(f64, o.keep, o.count));
                const square = o.squares[i] / (1 - std.math.pow(f64, o.keep_squares, o.count));
                return o.rate * mean / (@sqrt(square) + 1e-8);
            },
        }
    }
};
// #endregion optimizer

// #region learn
/// The slopes of one batch, and its loss. `scratch` is empty again afterwards.
pub fn slopes(scratch: *std.heap.ArenaAllocator, network: Network, inputs: Grid, answers: []const usize) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const loss = try graph.cost(try network.forward(&graph, inputs), answers);
    graph.backward(loss);
    return graph.at(loss).values[0];
}

/// The loss, without learning anything.
pub fn lossOf(scratch: *std.heap.ArenaAllocator, network: Network, inputs: Grid, answers: []const usize) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    return graph.at(try graph.cost(try network.forward(&graph, inputs), answers)).values[0];
}
// #endregion learn

// #region test
fn walk(kind: @FieldType(Optimizer, "kind"), given: []const f64, places: []f64) !void {
    var values = [_]f64{1};
    var slope = [_]f64{0};
    const param: Grid = .{ .rows = 1, .cols = 1, .values = &values, .slopes = &slope };
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var optimizer: Optimizer = try .init(arena.allocator(), kind, 0.1, &.{param});
    for (given, places) |s, *place| {
        slope[0] = s;
        optimizer.step(&.{param});
        place.* = values[0];
    }
}

test "the first two steps, worked out by hand" {
    var places: [2]f64 = undefined;
    try walk(.plain, &.{ 4, 2 }, &places);
    try std.testing.expectApproxEqAbs(@as(f64, 0.6), places[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 0.4), places[1], 1e-9);
    try walk(.momentum, &.{ 4, 2 }, &places);
    try std.testing.expectApproxEqAbs(@as(f64, 0.6), places[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 0.6 - 0.1 * 5.6), places[1], 1e-9);
    // Adam's first step is always as large as the rate. The second: the means are 0.56 / 0.19 = 2.947 and
    // 0.019984 / 0.001999 = 9.997, so it's 0.1 x 2.947 / 3.162 = 0.0932.
    try walk(.adam, &.{ 4, 2 }, &places);
    try std.testing.expectApproxEqAbs(@as(f64, 0.9), places[0], 1e-6);
    try std.testing.expectApproxEqAbs(@as(f64, 0.8068), places[1], 1e-4);
}

test "Adam doesn't care how large the slopes are" {
    var small: [5]f64 = undefined;
    var large: [5]f64 = undefined;
    try walk(.adam, &.{ 0.01, 0.02, -0.01, 0.03, 0.01 }, &small);
    try walk(.adam, &.{ 100, 200, -100, 300, 100 }, &large);
    for (small, large) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-4);
}

test "a round of batches uses every row once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const inputs: Grid = try .init(arena.allocator(), 12, 1);
    var answers: [12]usize = undefined;
    for (&answers, inputs.values, 0..) |*answer, *x, i| {
        answer.* = i;
        x.* = @floatFromInt(i);
    }
    var batches: Batches = try .init(arena.allocator(), 12, 1, 4);
    for (0..5) |_| {
        var seen: [12]u8 = @splat(0);
        for (0..3) |_| {
            batches.next(prng.random(), inputs, &answers);
            for (batches.answers, batches.inputs.values) |answer, x| {
                seen[answer] += 1;
                try std.testing.expectEqual(@as(f64, @floatFromInt(answer)), x); // the input still belongs to its answer
            }
        }
        for (seen) |times| try std.testing.expectEqual(1, times);
    }
}
// #endregion test
