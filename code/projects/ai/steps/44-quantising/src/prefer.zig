//! Learning from preferences: show the model two answers to the same instruction and make the better one more
//! likely than the worse one.
//!
//! Fine-tuning says "here is a good answer, make it likely". That needs a good answer to exist. A preference needs
//! only that one of two answers is better, which is a far easier thing to collect and the reason the method is
//! used on real models, where the pairs come from people choosing.
//!
//! The pairs here are made the same checkable way as step 41's examples: asked for a story about a cat, a story
//! with a cat in it is the better answer and a story without one is the worse. Nobody has to judge anything, so
//! the measurement afterwards is about the method and not about the labelling.
//!
//! The loss is DPO's. Against a frozen copy of the model it started as, it asks: has the better answer gained more
//! than the worse one? If the two models agree exactly, the loss is `log 2`, and that is worth testing.

const std = @import("std");
const Allocator = std.mem.Allocator;
const clip = @import("recall.zig").clip;
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const instruct = @import("instruct.zig");
const run = @import("run.zig");
const sentences = @import("sentences.zig");
const Gpt = @import("gpt.zig").Gpt;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

/// How strongly the loss holds the model to the one it started as. Larger keeps it closer.
///
/// This is the only thing stopping the model from pushing the worse answer's likelihood down for ever: once it
/// prefers the better answer by enough, `sigma(z)` is 1 and the loss is 0, and a loss of 0 asks for nothing. Too
/// small a beta and the run reaches that point and then falls apart.
pub var beta: f64 = 0.1;

// #region pairs
/// One instruction with two answers: the better one and the worse one. `from` is where the answer starts, and is
/// the same in both, because the instruction is the same.
pub const Pair = struct {
    better: []const u16,
    worse: []const u16,
    answersBetter: []const usize,
    answersWorse: []const usize,
    from: usize,
};

/// Builds the pairs. For each story that names exactly one of the things, the instruction asks for that thing, the
/// story is the better answer, and a story naming some *other* thing is the worse one.
///
/// The worse answer is a real story, well written and about nothing in particular. It is worse only in the one way
/// the instruction cares about, which is what makes the measurement afterwards mean something.
pub fn make(
    arena: Allocator,
    /// The instruction asking for each thing, already in pieces: `asked[i]` goes with `wanted[i]`.
    asked: []const []const u16,
    stories: []const []const u16,
    wanted: []const u16,
    least: usize,
) ![]Pair {
    var pairs: std.ArrayList(Pair) = .empty;
    // Stories grouped by the thing they name, so a worse answer can be drawn from a different group.
    const byThing = try arena.alloc(std.ArrayList([]const u16), wanted.len);
    for (byThing) |*list| list.* = .empty;
    for (stories) |story| {
        if (instruct.about(story, wanted)) |which| try byThing[which].append(arena, story);
    }

    for (wanted, 0..) |_, which| {
        const mine = byThing[which].items;
        // A thing with no stories of its own, or no other thing to draw a worse answer from, is skipped.
        if (mine.len == 0) continue;
        const other = (which + 1) % wanted.len;
        if (byThing[other].items.len == 0) continue;

        const start = asked[which];
        if (start.len + least + 1 > run.length) continue;
        const room = run.length + 1 - start.len;

        for (mine, 0..) |story, i| {
            const wrong = byThing[other].items[i % byThing[other].items.len];
            // As in `instruct.make`: the group comes from the whole story, but only `room` pieces of it are
            // kept, and a better answer that drops the thing it was asked for is not a better answer. The worse
            // side needs no such check, since the whole story it comes from never named the thing.
            if (std.mem.indexOfScalar(u16, story[0..@min(story.len, room)], wanted[which]) == null) continue;
            const better = try join(arena, start, story, room) orelse continue;
            const worse = try join(arena, start, wrong, room) orelse continue;
            try pairs.append(arena, .{
                .better = better[0..run.length],
                .worse = worse[0..run.length],
                .answersBetter = try answersOf(arena, better),
                .answersWorse = try answersOf(arena, worse),
                .from = start.len - 1,
            });
        }
    }
    return pairs.items;
}

/// The instruction and a story, as one window, or null if the story is too short to fill it.
fn join(arena: Allocator, asked: []const u16, story: []const u16, room: usize) !?[]u16 {
    if (story.len < room) return null;
    const both = try arena.alloc(u16, run.length + 1);
    @memcpy(both[0..asked.len], asked);
    @memcpy(both[asked.len..], story[0..room]);
    return both;
}

fn answersOf(arena: Allocator, both: []const u16) ![]usize {
    const answers = try arena.alloc(usize, run.length);
    for (answers, both[1..]) |*answer, piece| answer.* = piece;
    return answers;
}
// #endregion pairs

// #region loss
/// The total loss of an answer: `costFrom` averages over the rows it scores, and this undoes that, because a
/// preference is between whole answers and not between their per-word averages.
pub fn total(graph: *Graph, scores: Id, answers: []const usize, from: usize) !Id {
    const scored: f64 = @floatFromInt(answers.len - from);
    return graph.times(try graph.costFrom(scores, answers, from), try graph.number(scored));
}

/// DPO's loss for one pair.
///
/// `-log sigma(z)`, where `z` is how much more the model now prefers the better answer than the model it started
/// as did. `-log sigma(z)` is `log(1 + e^-z)`, which is `softly(-z)`.
///
/// The two reference readings are numbers, not nodes: the frozen model is not being trained, so nothing asks it
/// for a slope. When the two models agree, `z` is 0 and the loss is `log 2`.
pub fn pairLoss(graph: *Graph, betterNll: Id, worseNll: Id, refBetter: f64, refWorse: f64) !Id {
    // z = beta * ((logp_better - logp_worse) - (ref_better - ref_worse)), and a log-probability is minus an NLL.
    const mine = try graph.add(worseNll, try graph.times(betterNll, try graph.number(-1)));
    const theirs = refWorse - refBetter;
    const z = try graph.times(try graph.add(mine, try graph.number(-theirs)), try graph.number(beta));
    return graph.softly(try graph.times(z, try graph.number(-1)));
}
// #endregion loss

// #region tune
/// One helper's share of a preference step. The frozen model's two readings come in already worked out.
pub const Share = struct {
    net: *const Gpt,
    reference: *const Gpt,
    pairs: []const Pair,

    pub fn rows(job: Share) usize {
        return job.pairs.len;
    }

    pub fn run(job: Share, graph: *Graph, params: []Grid) !Id {
        const own = try sentences.leaves(graph, params);
        var sum = try graph.number(0);
        for (job.pairs) |pair| {
            const refBetter = try frozen(graph.arena, job.reference, pair.better, pair.answersBetter, pair.from);
            const refWorse = try frozen(graph.arena, job.reference, pair.worse, pair.answersWorse, pair.from);
            const betterNll = try total(graph, try job.net.scores(graph, own, pair.better), pair.answersBetter, pair.from);
            const worseNll = try total(graph, try job.net.scores(graph, own, pair.worse), pair.answersWorse, pair.from);
            sum = try graph.add(sum, try pairLoss(graph, betterNll, worseNll, refBetter, refWorse));
        }
        return graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(job.pairs.len))));
    }
};

/// One answer's total loss under a model nothing is training: a number, worked out in a graph of its own.
pub fn frozen(arena: Allocator, net: *const Gpt, text: []const u16, answers: []const usize, from: usize) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    var graph: Graph = .{ .arena = scratch.allocator() };
    const own = try sentences.leaves(&graph, net.params);
    const id = try total(&graph, try net.scores(&graph, own, text), answers, from);
    return graph.at(id).values[0];
}

/// One preference step over `batch` pairs, taken in order from `at`.
pub fn tune(
    arena: Allocator,
    net: *Gpt,
    reference: *const Gpt,
    crew: crews.Crew(Share),
    pairs: []const Pair,
    at: usize,
    rate: f64,
    limit: f64,
) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    // A pair is two readings, so a batch of pairs is twice the work of a batch of examples: half as many.
    const batch = run.batch / 2;
    const each = batch / crew.helpers.len;
    const jobs = try scratch.allocator().alloc(Share, crew.helpers.len);
    for (jobs, 0..) |*job, j| {
        const mine = try scratch.allocator().alloc(Pair, each);
        for (mine, 0..) |*one, i| one.* = pairs[(at * batch + j * each + i) % pairs.len];
        job.* = .{ .net = net, .reference = reference, .pairs = mine };
    }
    const loss = try crew.slopes(net.params, jobs);
    _ = clip(net.params, limit);
    net.optimizer.rate = rate;
    net.optimizer.step(net.params);
    return loss;
}
// #endregion tune

// #region check
/// How often the model gives the better answer of a pair a higher score than the worse one. This is the thing
/// preference training is for, and it is a count, not a loss.
pub fn prefers(arena: Allocator, net: *const Gpt, pairs: []const Pair, most: usize) !f64 {
    var right: usize = 0;
    const count = @min(most, pairs.len);
    for (pairs[0..count]) |pair| {
        const better = try frozen(arena, net, pair.better, pair.answersBetter, pair.from);
        const worse = try frozen(arena, net, pair.worse, pair.answersWorse, pair.from);
        // A lower loss is a higher score: the better answer should be the one the model finds less surprising.
        if (better < worse) right += 1;
    }
    return @as(f64, @floatFromInt(right)) / @as(f64, @floatFromInt(count));
}
// #endregion check

// #region test
test "with the two models agreeing, the loss is log 2" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    // The model reads both answers exactly as the frozen one does, so neither has gained on the other.
    const betterNll = try graph.number(7.5);
    const worseNll = try graph.number(9.25);
    const loss = try pairLoss(&graph, betterNll, worseNll, 7.5, 9.25);
    try std.testing.expectApproxEqAbs(@log(2.0), graph.at(loss).values[0], 1e-12);
}

test "preferring the better answer more than the frozen model did costs less than log 2" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    // The better answer has got likelier (a smaller loss) and the worse one has not moved.
    const loss = try pairLoss(&graph, try graph.number(6.5), try graph.number(9.25), 7.5, 9.25);
    try std.testing.expect(graph.at(loss).values[0] < @log(2.0));

    // And the other way costs more.
    var other: Graph = .{ .arena = arena.allocator() };
    const worse = try pairLoss(&other, try other.number(8.5), try other.number(9.25), 7.5, 9.25);
    try std.testing.expect(other.at(worse).values[0] > @log(2.0));
}

test "the loss pushes the better answer up and the worse answer down" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const betterNll = try graph.number(7.5);
    const worseNll = try graph.number(9.25);
    const loss = try pairLoss(&graph, betterNll, worseNll, 7.5, 9.25);
    graph.backward(loss);

    // These are losses, so a positive slope means "make this larger". The better answer's loss should be pushed
    // down and the worse answer's up, and by the same amount, since the two enter `z` with opposite signs.
    try std.testing.expect(graph.at(betterNll).slopes[0] > 0);
    try std.testing.expect(graph.at(worseNll).slopes[0] < 0);
    try std.testing.expectApproxEqAbs(
        graph.at(betterNll).slopes[0],
        -graph.at(worseNll).slopes[0],
        1e-12,
    );
}

test "softly is log(1 + e^x), and stays finite where that would overflow" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const x = try graph.number(0);
    try std.testing.expectApproxEqAbs(@log(2.0), graph.at(try graph.softly(x)).values[0], 1e-12);
    try std.testing.expectApproxEqAbs(
        @log(1 + @exp(2.0)),
        graph.at(try graph.softly(try graph.number(2))).values[0],
        1e-12,
    );
    // e^800 is infinity in an f64; log(1 + e^800) is 800.
    try std.testing.expectApproxEqAbs(800, graph.at(try graph.softly(try graph.number(800))).values[0], 1e-9);
}

test "both answers of a pair share their instruction and differ in their story" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    // Stand-in pieces: two things, and an instruction of four pieces for each.
    const wanted = [_]u16{ 101, 202 };
    const asked = [_][]const u16{ &.{ 1, 2, 3, 4 }, &.{ 1, 2, 5, 4 } };
    const stories = try madeUp(allocator, &wanted);
    const pairs = try make(allocator, &asked, stories, &wanted, 4);
    try std.testing.expect(pairs.len > 0);

    for (pairs) |pair| {
        // The instruction is shared, so the only thing the model can be preferring is the story.
        try std.testing.expectEqualSlices(u16, pair.better[0 .. pair.from + 1], pair.worse[0 .. pair.from + 1]);
        try std.testing.expect(!std.mem.eql(u16, pair.better, pair.worse));
        try std.testing.expectEqual(pair.better.len, run.length);
        try std.testing.expectEqual(pair.worse.len, run.length);
        // And the better answer really does contain the thing its instruction asked for, while the worse one
        // contains a different one. Without this the pairs could be the wrong way round and nothing would say so.
        const which = instruct.about(pair.better, &wanted).?;
        try std.testing.expectEqualSlices(u16, asked[which], pair.better[0 .. pair.from + 1]);
        try std.testing.expect(instruct.about(pair.worse, &wanted).? != which);
    }
}

/// Two long stories, one naming the first thing and one naming the second, for the test above.
fn madeUp(arena: Allocator, wanted: []const u16) ![]const []const u16 {
    const made = try arena.alloc([]const u16, 2);
    for (made, 0..) |*story, which| {
        const pieces = try arena.alloc(u16, 2 * run.length);
        // A filler piece that is none of the things, then the thing this story is about.
        for (pieces) |*piece| piece.* = 11;
        pieces[5] = wanted[which];
        story.* = pieces;
    }
    return made;
}
// #endregion test
