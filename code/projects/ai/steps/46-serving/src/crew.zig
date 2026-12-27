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
/// Several threads that find the slopes of a batch together. `Job` says what one helper does: it holds whatever that
/// piece of work needs, has `run(graph, params) !Id`, which builds the graph with those weights and returns the loss,
/// and `rows()`, how many rows that loss is the mean of — the crew weights by it, since the helpers' shares are only
/// equal when their jobs are.
pub fn Crew(comptime Job: type) type {
    return struct {
        helpers: []Helper,

        const Self = @This();

        /// The weights are the same for all helpers. But each one collects its slopes in a place of its own, so nobody gets in the
        /// way of the others.
        const Helper = struct {
            scratch: std.heap.ArenaAllocator,
            params: []Grid,
            result: anyerror!f64 = 0,

            fn work(helper: *Helper, job: Job) void {
                helper.result = helper.learn(job);
            }

            fn learn(helper: *Helper, job: Job) !f64 {
                defer _ = helper.scratch.reset(.retain_capacity);
                var graph: Graph = .{ .arena = helper.scratch.allocator() };
                const loss = try job.run(&graph, helper.params);
                graph.backward(loss);
                return graph.at(loss).values[0];
            }
        };

        pub fn init(arena: Allocator, count: usize, params: []const Grid) !Self {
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

        pub fn deinit(crew: Self) void {
            for (crew.helpers) |helper| helper.scratch.deinit();
        }

        /// Adds the slopes of one job each to those of `params`, and returns the mean loss. One job per helper.
        pub fn slopes(crew: Self, params: []const Grid, jobs: []const Job) !f64 {
            std.debug.assert(jobs.len == crew.helpers.len);
            var threads: [64]std.Thread = undefined;
            var started: usize = 0;
            defer for (threads[0..started]) |thread| thread.join();
            var rows: usize = 0;
            for (jobs) |job| rows += job.rows();
            // Jobs that hold no rows at all are what `speed.overhead` times: what starting the threads and
            // merging their slopes costs whatever the work is. Every helper has to run for that to measure
            // anything, so there they share equally. Otherwise a helper given nothing is left out rather than
            // run on an empty batch.
            const idle = rows == 0;
            for (crew.helpers, jobs) |*helper, job| {
                if (!idle and job.rows() == 0) continue;
                threads[started] = try std.Thread.spawn(.{}, Helper.work, .{ helper, job });
                started += 1;
            }
            for (threads[0..started]) |thread| thread.join();
            started = 0;
            var loss: f64 = 0;
            // By rows, not by helper: an equal share is only right when the jobs are the same size, and after
            // the remainder is dealt out they are not.
            for (crew.helpers, jobs) |helper, job| {
                if (!idle and job.rows() == 0) continue;
                const share = if (idle)
                    1 / @as(f64, @floatFromInt(crew.helpers.len))
                else
                    @as(f64, @floatFromInt(job.rows())) / @as(f64, @floatFromInt(rows));
                loss += share * try helper.result;
                for (params, helper.params) |param, own| {
                    for (param.slopes, own.slopes) |*sum, *slope| {
                        sum.* += share * slope.*;
                        slope.* = 0;
                    }
                }
            }
            return loss;
        }
    };
}

/// One helper's share of a batch of pictures: the rows it was given, through the network.
pub const Batch = struct {
    net: Network,
    inputs: Grid,
    answers: []const usize,

    pub fn rows(job: Batch) usize {
        return job.inputs.rows;
    }

    pub fn run(job: Batch, graph: *Graph, params: []Grid) !graphs.Id {
        var own = job.net;
        own.params = params;
        return graph.cost(try own.forward(graph, job.inputs), job.answers);
    }
};
// #endregion crew

// #region round
/// One round, as in training.zig, but with a crew. `vary` may change each picture before the network gets it.
pub fn round(
    crew: Crew(Batch),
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
        // The rows a batch does not divide evenly go one each to the first helpers, rather than off the end.
        const jobs = try scratch.allocator().alloc(Batch, crew.helpers.len);
        const part = many / jobs.len;
        const over = many % jobs.len;
        var row: usize = 0;
        for (jobs, 0..) |*job, i| {
            const rows = part + @intFromBool(i < over);
            job.* = .{
                .net = net,
                .inputs = .{ .rows = rows, .cols = inputs.cols, .values = inputs.values[row * inputs.cols ..][0 .. rows * inputs.cols], .slopes = &.{} },
                .answers = answers[row..][0..rows],
            };
            row += rows;
        }
        sum += try crew.slopes(net.params, jobs);
        optimizer.step(net.params);
        batches += 1;
    }
    return sum / @as(f64, @floatFromInt(batches));
}
// #endregion round

// #region test
test "an uneven split still matches one graph over all the rows" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(26);
    const net: Network = try .init(arena.allocator(), prng.random(), &.{ 3, 5, 2 });
    // Eight rows between three helpers: two of them take three, one takes two. The old split gave each two and
    // left the last two rows out altogether.
    const inputs: Grid = try .fixed(arena.allocator(), 8, 3);
    for (inputs.values) |*v| v.* = prng.random().floatNorm(f64);
    const answers = [_]usize{ 0, 1, 1, 0, 1, 0, 0, 1 };

    var graph: Graph = .{ .arena = arena.allocator() };
    const cost = try graph.cost(try net.forward(&graph, inputs), &answers);
    graph.backward(cost);
    const whole = try arena.allocator().dupe(f64, net.params[0].slopes);
    const loss = graph.at(cost).values[0];
    for (net.params) |param| @memset(param.slopes, 0);

    const crew: Crew(Batch) = try .init(arena.allocator(), 3, net.params);
    defer crew.deinit();
    var jobs: [3]Batch = undefined;
    var row: usize = 0;
    for (&jobs, 0..) |*job, i| {
        const rows: usize = 2 + @as(usize, @intFromBool(i < 2));
        job.* = .{
            .net = net,
            .inputs = .{ .rows = rows, .cols = 3, .values = inputs.values[row * 3 ..][0 .. rows * 3], .slopes = &.{} },
            .answers = answers[row..][0..rows],
        };
        row += rows;
    }
    try std.testing.expectEqual(8, row);

    const together = try crew.slopes(net.params, &jobs);
    try std.testing.expectApproxEqRel(loss, together, 1e-12);
    for (whole, net.params[0].slopes) |one, many| try std.testing.expectApproxEqRel(one, many, 1e-12);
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

    const crew: Crew(Batch) = try .init(arena.allocator(), 4, net.params);
    defer crew.deinit();
    var jobs: [4]Batch = undefined;
    for (&jobs, 0..) |*job, i| job.* = .{
        .net = net,
        .inputs = .{ .rows = 2, .cols = 3, .values = inputs.values[i * 6 ..][0..6], .slopes = &.{} },
        .answers = answers[i * 2 ..][0..2],
    };
    // Two batches: the helpers mustn't bring along anything from the one before.
    for (0..2) |_| {
        for (net.params) |param| @memset(param.slopes, 0);
        const loss = try crew.slopes(net.params, &jobs);
        try std.testing.expectApproxEqAbs(graph.at(cost).values[0], loss, 1e-12);
        for (expected, net.params[0].slopes) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-12);
    }
}
// #endregion test
