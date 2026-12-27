//! Several threads that find the slopes of a batch together.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Network = @import("network.zig").Network;
const Optimizer = @import("optimizer.zig").Optimizer;
const Pictures = @import("digits.zig").Pictures;
const training = @import("training.zig");

// #region crew
pub const Crew = struct {
    helpers: []Helper,

    /// The weights are the same for all helpers. But each one collects its slopes in a place of its own, so nobody gets in the
    /// way of the others.
    const Helper = struct {
        scratch: std.heap.ArenaAllocator,
        params: []Grid,
        result: anyerror!f64 = 0,

        fn work(helper: *Helper, net: anytype, inputs: Grid, answers: []const usize) void {
            helper.result = helper.learn(net, inputs, answers);
        }

        fn learn(helper: *Helper, net: anytype, inputs: Grid, answers: []const usize) !f64 {
            defer _ = helper.scratch.reset(.retain_capacity);
            var own = net;
            own.params = helper.params;
            var graph: Graph = .{ .arena = helper.scratch.allocator() };
            const loss = try graph.cost(try own.forward(&graph, inputs), answers);
            graph.backward(loss);
            return graph.at(loss).values[0];
        }
    };

    pub fn init(arena: Allocator, count: usize, params: []const Grid) !Crew {
        const helpers = try arena.alloc(Helper, count);
        for (helpers) |*helper| {
            helper.* = .{ .scratch = .init(std.heap.page_allocator), .params = try arena.dupe(Grid, params) };
            for (helper.params) |*param| {
                param.slopes = try arena.alloc(f64, param.values.len);
                @memset(param.slopes, 0);
            }
        }
        return .{ .helpers = helpers };
    }

    pub fn deinit(crew: Crew) void {
        for (crew.helpers) |helper| helper.scratch.deinit();
    }

    /// Adds the slopes of a batch to those of `net`, and returns its loss. Each helper gets an equal part of the rows.
    pub fn slopes(crew: Crew, net: anytype, inputs: Grid, answers: []const usize) !f64 {
        std.debug.assert(answers.len > 0);
        // The rows a batch does not divide evenly go one each to the first helpers, rather than off the end.
        // The last batch of a round is whatever is left over, so it is often smaller than the crew's own share
        // and sometimes smaller than the crew.
        const part = answers.len / crew.helpers.len;
        const over = answers.len % crew.helpers.len;
        var counts: [64]usize = undefined;
        var starts: [64]usize = undefined;
        var at: usize = 0;
        for (0..crew.helpers.len) |i| {
            counts[i] = part + @intFromBool(i < over);
            starts[i] = at;
            at += counts[i];
        }
        var threads: [64]std.Thread = undefined;
        var started: usize = 0;
        defer for (threads[0..started]) |thread| thread.join();
        for (crew.helpers, 0..) |*helper, i| {
            if (counts[i] == 0) continue; // a batch smaller than the crew leaves someone idle
            const rows: Grid = .{
                .rows = counts[i],
                .cols = inputs.cols,
                .values = inputs.values[starts[i] * inputs.cols ..][0 .. counts[i] * inputs.cols],
                .slopes = &.{},
            };
            threads[started] = try std.Thread.spawn(.{}, Helper.work, .{ helper, net, rows, answers[starts[i]..][0..counts[i]] });
            started += 1;
        }
        for (threads[0..started]) |thread| thread.join();
        started = 0;
        var loss: f64 = 0;
        // By rows, not by helper: an equal share is only right when the jobs are the same size.
        for (crew.helpers, 0..) |helper, i| {
            if (counts[i] == 0) continue;
            const share = @as(f64, @floatFromInt(counts[i])) / @as(f64, @floatFromInt(answers.len));
            loss += share * try helper.result;
            for (net.params, helper.params) |param, own| {
                for (param.slopes, own.slopes) |*sum, *slope| {
                    sum.* += share * slope.*;
                    slope.* = 0;
                }
            }
        }
        return loss;
    }
};
// #endregion crew

// #region round
/// One round, as in training.zig, but with a crew. `vary` may change each picture before the network gets it.
pub fn round(
    crew: Crew,
    scratch: *std.heap.ArenaAllocator,
    net: anytype,
    optimizer: *Optimizer,
    pictures: Pictures,
    order: []usize,
    size: usize,
    random: std.Random,
    vary: ?*const fn (std.Random, *[3072]f64) void,
) !f64 {
    std.debug.assert(size > 0);
    random.shuffle(usize, order);
    var sum: f64 = 0;
    // Every picture once, so the last batch is whatever is left over: `order.len / size` would drop it.
    var batches: usize = 0;
    var start: usize = 0;
    while (start < order.len) : (start += size) {
        const many = @min(size, order.len - start);
        defer _ = scratch.reset(.retain_capacity);
        const inputs: Grid = try .fixed(scratch.allocator(), many, pictures.high * pictures.wide);
        const answers = try scratch.allocator().alloc(usize, many);
        training.fill(pictures, order[start..][0..many], inputs, answers);
        if (vary) |change| for (0..many) |row| change(random, inputs.values[3072 * row ..][0..3072]);
        sum += try crew.slopes(net, inputs, answers);
        optimizer.step(net.params);
        batches += 1;
    }
    return sum / @as(f64, @floatFromInt(batches));
}
// #endregion round

// #region test
test "an uneven batch still matches one graph over all the rows" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(26);
    const net: Network = try .init(arena.allocator(), prng.random(), &.{ 3, 5, 2 });
    // Eight rows between three helpers: two take three, one takes two. The split used to assert they divide
    // evenly, so the partial batch at the end of a round brought the whole round down.
    const inputs: Grid = try .fixed(arena.allocator(), 8, 3);
    for (inputs.values) |*v| v.* = prng.random().floatNorm(f64);
    const answers = [_]usize{ 0, 1, 1, 0, 1, 0, 0, 1 };

    var graph: Graph = .{ .arena = arena.allocator() };
    const cost = try graph.cost(try net.forward(&graph, inputs), &answers);
    graph.backward(cost);
    const whole = try arena.allocator().dupe(f64, net.params[0].slopes);
    const loss = graph.at(cost).values[0];
    for (net.params) |param| @memset(param.slopes, 0);

    const crew: Crew = try .init(arena.allocator(), 3, net.params);
    defer crew.deinit();
    const together = try crew.slopes(net, inputs, &answers);
    try std.testing.expectApproxEqRel(loss, together, 1e-12);
    for (whole, net.params[0].slopes) |one, many| try std.testing.expectApproxEqRel(one, many, 1e-12);

    // Fewer rows than helpers: the ones left over sit out rather than run on nothing.
    for (net.params) |param| @memset(param.slopes, 0);
    const two: Grid = .{ .rows = 2, .cols = 3, .values = inputs.values[0..6], .slopes = &.{} };
    const small = try crew.slopes(net, two, answers[0..2]);
    try std.testing.expect(std.math.isFinite(small));
}

test "four helpers find the same slopes as one graph" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(25);
    const net: Network = try .init(arena.allocator(), prng.random(), &.{ 3, 5, 2 });
    const inputs: Grid = try .fixed(arena.allocator(), 8, 3);
    for (inputs.values) |*v| v.* = prng.random().floatNorm(f64);
    const answers = [_]usize{ 0, 1, 1, 0, 1, 0, 0, 1 };

    // All eight rows at once, without any helpers.
    var graph: Graph = .{ .arena = arena.allocator() };
    const cost = try graph.cost(try net.forward(&graph, inputs), &answers);
    graph.backward(cost);
    const expected = try arena.allocator().dupe(f64, net.params[0].slopes);

    const crew: Crew = try .init(arena.allocator(), 4, net.params);
    defer crew.deinit();
    // Two batches: the helpers mustn't bring along anything from the one before.
    for (0..2) |_| {
        for (net.params) |param| @memset(param.slopes, 0);
        const loss = try crew.slopes(net, inputs, &answers);
        try std.testing.expectApproxEqAbs(graph.at(cost).values[0], loss, 1e-12);
        for (expected, net.params[0].slopes) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-12);
    }
}
// #endregion test
