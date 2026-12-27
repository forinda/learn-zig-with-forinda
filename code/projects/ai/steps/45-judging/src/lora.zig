//! LoRA: leave the trained weights alone and learn a small change beside them.
//!
//! A weight grid `W` of `rows × cols` is replaced, in the forward pass, by `W + A·B`, where `A` is `rows × rank`
//! and `B` is `rank × cols`. `W` never moves. Only `A` and `B` are trained, and there are far fewer of them.
//!
//! `B` starts at zero, so `A·B` is zero, so the model begins the tuning as exactly the model it was. That is the
//! property worth testing: a tuning method that quietly changes the model before it has learned anything is one
//! whose results you cannot read.

const std = @import("std");
const Allocator = std.mem.Allocator;
const attention = @import("attention.zig");
const graphs = @import("graph.zig");
const Gpt = @import("gpt.zig").Gpt;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;
const clip = @import("recall.zig").clip;
const crews = @import("crew.zig");
const instruct = @import("instruct.zig");
const run = @import("run.zig");

// #region worth
/// Whether a rank-`rank` adapter for this grid is smaller than the grid itself.
///
/// `A` and `B` hold `rank * (rows + cols)` numbers against the grid's `rows * cols`, so the answer is no for a
/// short grid: the model's levelling rows are `1 × 64`, and a rank-4 adapter for one would hold 260 numbers in
/// place of 64. This is the whole of LoRA's arithmetic, and it is why the method is for big matrices.
pub fn worthIt(grid: Grid, rank: usize) bool {
    return rank * (grid.rows + grid.cols) < grid.rows * grid.cols;
}
// #endregion worth

// #region lora
pub const Lora = struct {
    rank: usize,
    /// Which of the model's params each adapter stands in front of.
    which: []usize,
    /// `rows × rank`, scattered to start, and `rank × cols`, zero to start.
    down: []Grid,
    up: []Grid,
    /// `down` and `up` together: the only grids that move.
    params: []Grid,
    optimizer: Optimizer,

    pub fn init(arena: Allocator, random: std.Random, net: Gpt, rank: usize) !Lora {
        var which: std.ArrayList(usize) = .empty;
        for (net.params, 0..) |param, i| if (worthIt(param, rank)) try which.append(arena, i);

        const down = try arena.alloc(Grid, which.items.len);
        const up = try arena.alloc(Grid, which.items.len);
        const params = try arena.alloc(Grid, 2 * which.items.len);
        for (which.items, down, up, 0..) |at, *a, *b, i| {
            const param = net.params[at];
            a.* = try attention.scatter(arena, random, param.rows, rank);
            // Zero, so the model starts the tuning unchanged. `.init` already gives zeros; this says why.
            b.* = try Grid.init(arena, rank, param.cols);
            params[2 * i] = a.*;
            params[2 * i + 1] = b.*;
        }
        return .{
            .rank = rank,
            .which = which.items,
            .down = down,
            .up = up,
            .params = params,
            .optimizer = try .init(arena, .adam, 0.01, params),
        };
    }

    /// The model's weights as the forward pass should see them: the grid itself, or `W + A·B` where there is an
    /// adapter. The model's own grids go in as leaves and no slope is ever asked of them.
    pub fn leaves(lora: Lora, graph: *Graph, net: Gpt) ![]Id {
        const own = try graph.arena.alloc(Id, net.params.len);
        for (own, net.params) |*id, param| id.* = try graph.leaf(param);
        for (lora.which, lora.down, lora.up) |at, a, b| {
            const change = try graph.dot(try graph.leaf(a), try graph.leaf(b));
            own[at] = try graph.add(own[at], change);
        }
        return own;
    }

    /// How many numbers the adapters hold, against how many the model does.
    pub fn counts(lora: Lora, net: Gpt) struct { adapters: usize, model: usize, adapted: usize } {
        var adapters: usize = 0;
        for (lora.params) |param| adapters += param.values.len;
        var model: usize = 0;
        for (net.params) |param| model += param.values.len;
        var adapted: usize = 0;
        for (lora.which) |at| adapted += net.params[at].values.len;
        return .{ .adapters = adapters, .model = model, .adapted = adapted };
    }
};
// #endregion lora

// #region test
test "an adapter is only worth it when it is smaller than the grid it adapts" {
    // The model's big grids: worth adapting at rank 4.
    try std.testing.expect(worthIt(.{ .rows = 64, .cols = 256, .values = &.{}, .slopes = &.{} }, 4));
    try std.testing.expect(worthIt(.{ .rows = 2048, .cols = 64, .values = &.{}, .slopes = &.{} }, 4));
    // A levelling row is 1 × 64: a rank-4 adapter would hold 260 numbers in place of 64.
    try std.testing.expect(!worthIt(.{ .rows = 1, .cols = 64, .values = &.{}, .slopes = &.{} }, 4));
    // And a rank as large as the grid is never worth it, however big the grid.
    try std.testing.expect(!worthIt(.{ .rows = 64, .cols = 64, .values = &.{}, .slopes = &.{} }, 64));
}

test "at the start the adapters change nothing at all" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var rolls: std.Random.DefaultPrng = .init(7);
    const net: Gpt = try .init(allocator, rolls.random(), .{ .words = 64, .size = 16, .heads = 2, .depth = 2 });
    const lora: Lora = try .init(allocator, rolls.random(), net, 4);

    const text = [_]u16{ 3, 9, 14, 2, 8 };
    var plain: Graph = .{ .arena = allocator };
    const bare = try net.scores(&plain, try sentencesLeaves(&plain, net.params), &text);

    var with: Graph = .{ .arena = allocator };
    const adapted = try net.scores(&with, try lora.leaves(&with, net), &text);

    // Not close: the same. `B` is zero, so `A·B` is zero, and adding zero changes no number.
    try std.testing.expectEqualSlices(f64, plain.at(bare).values, with.at(adapted).values);
}

test "once B has moved off zero the adapters do change the scores" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var rolls: std.Random.DefaultPrng = .init(7);
    const net: Gpt = try .init(allocator, rolls.random(), .{ .words = 64, .size = 16, .heads = 2, .depth = 2 });
    const lora: Lora = try .init(allocator, rolls.random(), net, 4);
    for (lora.up) |b| for (b.values) |*value| {
        value.* = 0.01;
    };

    const text = [_]u16{ 3, 9, 14, 2, 8 };
    var plain: Graph = .{ .arena = allocator };
    const bare = try net.scores(&plain, try sentencesLeaves(&plain, net.params), &text);
    var with: Graph = .{ .arena = allocator };
    const adapted = try net.scores(&with, try lora.leaves(&with, net), &text);

    var moved = false;
    for (plain.at(bare).values, with.at(adapted).values) |was, now| {
        if (was != now) moved = true;
    }
    try std.testing.expect(moved);
}

test "a step moves the adapters and leaves every one of the model's weights exactly where it was" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var rolls: std.Random.DefaultPrng = .init(7);
    const net: Gpt = try .init(allocator, rolls.random(), .{ .words = 64, .size = 16, .heads = 2, .depth = 2 });
    const lora: Lora = try .init(allocator, rolls.random(), net, 4);

    var graph: Graph = .{ .arena = allocator };
    const text = [_]u16{ 3, 9, 14, 2, 8 };
    const answers = [_]usize{ 9, 14, 2, 8, 1 };
    const cost = try graph.cost(try net.scores(&graph, try lora.leaves(&graph, net), &text), &answers);
    graph.backward(cost);

    // A slope does reach the model's own weights, and has to: the chain to an adapter runs through them. Freezing
    // them is not a matter of stopping the slope, which is why this test is about the step and not the slope.
    var onModel: f64 = 0;
    for (net.params) |param| for (param.slopes) |slope| {
        onModel += @abs(slope);
    };
    try std.testing.expect(onModel > 0);

    const before = try allocator.alloc([]f64, net.params.len);
    for (before, net.params) |*copy, param| copy.* = try allocator.dupe(f64, param.values);

    var optimizer = lora.optimizer;
    optimizer.step(lora.params);

    // The optimizer was handed the adapters and nothing else, so the model cannot move however large its slopes are.
    for (before, net.params) |was, param| try std.testing.expectEqualSlices(f64, was, param.values);

    // And the adapters did move, so the step was a real one.
    var moved = false;
    for (lora.params) |param| for (param.values) |value| {
        if (value != 0) moved = true;
    };
    try std.testing.expect(moved);
}

/// The plain version, for the tests above: every param a leaf, no adapters.
fn sentencesLeaves(graph: *Graph, params: []const Grid) ![]Id {
    const own = try graph.arena.alloc(Id, params.len);
    for (own, params) |*id, param| id.* = try graph.leaf(param);
    return own;
}
// #endregion test

// #region tune
/// The model's grids as one helper should see them: the same numbers, shared and only read, with slopes of its own.
///
/// Several helpers run a backward pass at once. A slope does reach the model's weights, so they need somewhere to
/// land, and it cannot be one buffer shared between threads. Nothing ever applies these: they are written and
/// thrown away. The numbers themselves are shared, because no one writes to them.
pub fn shadow(arena: Allocator, params: []const Grid) ![]Grid {
    const mine = try arena.alloc(Grid, params.len);
    for (mine, params) |*copy, param| {
        copy.* = param;
        copy.slopes = try arena.alloc(f64, param.values.len);
    }
    return mine;
}

/// One helper's share of a LoRA tuning step. `params` is this helper's own `down`/`up` pairs, in order.
pub const Share = struct {
    net: *const Gpt,
    seen: []Grid,
    which: []const usize,
    pairs: []const instruct.Pair,

    pub fn rows(job: Share) usize {
        return job.pairs.len; // what `run` divides by: the examples, not the adapted grids
    }

    pub fn run(job: Share, graph: *Graph, params: []Grid) !Id {
        const own = try graph.arena.alloc(Id, job.seen.len);
        for (own, job.seen) |*id, param| id.* = try graph.leaf(param);
        for (job.which, 0..) |at, i| {
            const change = try graph.dot(try graph.leaf(params[2 * i]), try graph.leaf(params[2 * i + 1]));
            own[at] = try graph.add(own[at], change);
        }
        var sum = try graph.number(0);
        for (job.pairs) |pair| {
            const scores = try job.net.scores(graph, own, pair.text);
            sum = try graph.add(sum, try graph.costFrom(scores, pair.answers, pair.from));
        }
        return graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(job.pairs.len))));
    }
};

/// One LoRA tuning step over `batch` examples, taken in order from `at`. The model does not move.
pub fn tune(
    arena: Allocator,
    net: *const Gpt,
    lora: *Lora,
    crew: crews.Crew(Share),
    seen: [][]Grid,
    pairs: []const instruct.Pair,
    at: usize,
    rate: f64,
    limit: f64,
) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    const each = run.batch / crew.helpers.len;
    const jobs = try scratch.allocator().alloc(Share, crew.helpers.len);
    for (jobs, seen, 0..) |*job, mineSeen, j| {
        const mine = try scratch.allocator().alloc(instruct.Pair, each);
        for (mine, 0..) |*one, i| one.* = pairs[(at * run.batch + j * each + i) % pairs.len];
        job.* = .{ .net = net, .seen = mineSeen, .which = lora.which, .pairs = mine };
    }
    const loss = try crew.slopes(lora.params, jobs);
    _ = clip(lora.params, limit);
    lora.optimizer.rate = rate;
    lora.optimizer.step(lora.params);
    return loss;
}

/// The loss on examples the tuning never learned from, with the adapters in place.
pub fn check(arena: Allocator, net: *const Gpt, lora: Lora, pairs: []const instruct.Pair, most: usize) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    var sum: f64 = 0;
    const count = @min(most, pairs.len);
    for (pairs[0..count]) |pair| {
        defer _ = scratch.reset(.retain_capacity); // one graph at a time, not one per example
        var graph: Graph = .{ .arena = scratch.allocator() };
        const scores = try net.scores(&graph, try lora.leaves(&graph, net.*), pair.text);
        sum += graph.at(try graph.costFrom(scores, pair.answers, pair.from)).values[0];
    }
    return sum / @as(f64, @floatFromInt(count));
}
// #endregion tune
