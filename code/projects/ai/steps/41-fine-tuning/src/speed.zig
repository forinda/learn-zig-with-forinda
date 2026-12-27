//! Where the time goes in a training batch, and how much each way of going faster gives back.

const std = @import("std");
const Allocator = std.mem.Allocator;
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const Gpt = @import("gpt.zig").Gpt;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

/// A model the size of the one stage 8 trains: 2,048 pieces, 128 numbers a word, four blocks.
pub const options: Gpt.Options = .{ .words = 2048, .size = 128, .heads = 4, .depth = 4 };
pub const length = 64;
pub const batch = 12;

// #region work
/// One helper's share of a batch of text: a few pieces of writing, each read and guessed word by word.
pub const Writing = struct {
    net: *const Gpt,
    texts: []const []const u8,
    answers: []const []const usize,

    pub fn rows(job: Writing) usize {
        return job.texts.len;
    }

    pub fn run(job: Writing, graph: *Graph, params: []Grid) !Id {
        const own = try sentences.leaves(graph, params);
        var sum = try graph.number(0);
        for (job.texts, job.answers) |text, next| {
            sum = try graph.add(sum, try graph.cost(try job.net.scores(graph, own, text), next));
        }
        return graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(job.texts.len))));
    }
};

/// Make-believe text: the shapes are what matter for the time, not what the words say.
pub fn invent(arena: Allocator, random: std.Random, many: usize) !struct { [][]const u8, [][]const usize } {
    const texts = try arena.alloc([]const u8, many);
    const answers = try arena.alloc([]const usize, many);
    for (texts, answers) |*text, *next| {
        const letters = try arena.alloc(u8, length);
        const wanted = try arena.alloc(usize, length);
        for (letters, wanted) |*letter, *answer| {
            letter.* = random.int(u8);
            answer.* = random.uintLessThan(usize, options.words);
        }
        text.* = letters;
        next.* = wanted;
    }
    return .{ texts, answers };
}
// #endregion work

// #region time
/// One batch in one thread, with the times of its three parts.
pub const Split = struct { forward: f64, backward: f64, step: f64 };

pub fn once(io: std.Io, scratch: *std.heap.ArenaAllocator, net: *Gpt, texts: []const []const u8, answers: []const []const usize) !Split {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const own = try sentences.leaves(&graph, net.params);
    var clock: std.Io.Timestamp = .now(io, .awake);
    var sum = try graph.number(0);
    for (texts, answers) |text, next| {
        sum = try graph.add(sum, try graph.cost(try net.scores(&graph, own, text), next));
    }
    const loss = try graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(texts.len))));
    const forward = since(io, clock);
    clock = .now(io, .awake);
    graph.backward(loss);
    const backward = since(io, clock);
    clock = .now(io, .awake);
    net.optimizer.step(net.params);
    return .{ .forward = forward, .backward = backward, .step = since(io, clock) };
}

/// The same batch over several threads, each with its own graph and its own slopes.
pub fn together(io: std.Io, crew: crews.Crew(Writing), net: *Gpt, texts: []const []const u8, answers: []const []const usize) !f64 {
    // Every text, so this measures the same work `once` does: the leftovers go one each to the first helpers
    // instead of off the end, which would quietly compare a smaller batch against a whole one.
    const part = texts.len / crew.helpers.len;
    const over = texts.len % crew.helpers.len;
    var jobs: [64]Writing = undefined;
    var at: usize = 0;
    for (0..crew.helpers.len) |i| {
        const many = part + @intFromBool(i < over);
        jobs[i] = .{ .net = net, .texts = texts[at..][0..many], .answers = answers[at..][0..many] };
        at += many;
    }
    const clock: std.Io.Timestamp = .now(io, .awake);
    _ = try crew.slopes(net.params, jobs[0..crew.helpers.len]);
    net.optimizer.step(net.params);
    return since(io, clock);
}

/// What the threads cost whatever the work is: starting them, and adding every helper's slopes into one set.
pub fn overhead(io: std.Io, arena: Allocator, net: *Gpt, many: usize) !f64 {
    const crew: crews.Crew(Writing) = try .init(arena, many, net.params);
    defer crew.deinit();
    var nothing: [64]Writing = undefined;
    for (0..many) |i| nothing[i] = .{ .net = net, .texts = &.{}, .answers = &.{} };
    _ = try crew.slopes(net.params, nothing[0..many]);
    const clock: std.Io.Timestamp = .now(io, .awake);
    for (0..5) |_| _ = try crew.slopes(net.params, nothing[0..many]);
    return since(io, clock) / 5;
}

pub fn since(io: std.Io, start: std.Io.Timestamp) f64 {
    return @as(f64, @floatFromInt(start.untilNow(io, .awake).toNanoseconds())) / 1e6;
}
// #endregion time

// #region count
/// How many multiply-adds a batch asks for, counted from the shapes of its matrices.
pub fn mulAdds(net: *const Gpt, scratch: *std.heap.ArenaAllocator, texts: []const []const u8, answers: []const []const usize) !usize {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const own = try sentences.leaves(&graph, net.params);
    for (texts, answers) |text, next| _ = try graph.cost(try net.scores(&graph, own, text), next);
    var sum: usize = 0;
    for (graph.nodes.items) |node| switch (node.op) {
        .dot => |of| sum += graph.at(of[0]).rows * graph.at(of[0]).cols * graph.at(of[1]).cols,
        else => {},
    };
    return sum;
}
// #endregion count

test "a batch over four threads finds the same slopes as one thread" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const small: Gpt.Options = .{ .words = 32, .size = 16, .heads = 2, .depth = 2 };
    var prng: std.Random.DefaultPrng = .init(37);
    var net: Gpt = try .init(arena.allocator(), prng.random(), small);
    const texts = try arena.allocator().alloc([]const u8, 8);
    const answers = try arena.allocator().alloc([]const usize, 8);
    for (texts, answers) |*text, *next| {
        const letters = try arena.allocator().alloc(u8, 6);
        const wanted = try arena.allocator().alloc(usize, 6);
        for (letters, wanted) |*letter, *answer| {
            letter.* = prng.random().uintLessThan(u8, small.words);
            answer.* = prng.random().uintLessThan(usize, small.words);
        }
        text.* = letters;
        next.* = wanted;
    }

    // All eight in one graph.
    var graph: Graph = .{ .arena = arena.allocator() };
    const job: Writing = .{ .net = &net, .texts = texts, .answers = answers };
    const loss = try job.run(&graph, net.params);
    graph.backward(loss);
    const alone = try arena.allocator().dupe(f64, net.params[0].slopes);

    for (net.params) |param| @memset(param.slopes, 0);
    const crew: crews.Crew(Writing) = try .init(arena.allocator(), 4, net.params);
    defer crew.deinit();
    var jobs: [4]Writing = undefined;
    for (&jobs, 0..) |*piece, i| piece.* = .{ .net = &net, .texts = texts[i * 2 ..][0..2], .answers = answers[i * 2 ..][0..2] };
    const shared = try crew.slopes(net.params, &jobs);
    try std.testing.expectApproxEqAbs(graph.at(loss).values[0], shared, 1e-12);
    for (alone, net.params[0].slopes) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-12);
}
