//! Fine-tuning: going on training, with examples of an instruction and its answer.
//!
//! The model from stage 8 writes stories. It does not do what it is told, because nothing ever told it anything —
//! it only ever saw stories, so that is what it writes, whatever you start it with.
//!
//! Fine-tuning is the same training loop on different text. Each example is an instruction and an answer, read as
//! one piece of text, and the only new idea is which words are scored. The instruction is given, not written. Asking
//! the model to predict it teaches it to invent instructions, which is not the job. So the instruction's words are
//! read and not scored, and `graph.costFrom` is where that happens.
//!
//! The examples here are made out of TinyStories itself, which keeps the whole thing checkable: the instruction asks
//! for a story about a thing, and the answer is a story that really does contain that thing. Afterwards, asking for
//! each thing in turn and counting how often it appears is a number, not an opinion.

const std = @import("std");
const Allocator = std.mem.Allocator;
const clip = @import("recall.zig").clip;
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Gpt = @import("gpt.zig").Gpt;
const run = @import("run.zig");
const sentences = @import("sentences.zig");
const tokens = @import("tokens.zig");

// #region things
/// The things an instruction can ask for. Every one is a single piece with the space in front of it, which is what
/// makes "did the story say it?" an exact check rather than a search through text.
pub const things = [_][]const u8{
    "cat",   "dog",  "ball", "tree", "bird",   "box",
    "cake",  "car",  "frog", "bear", "duck",   "fish",
    "boat",  "star", "hat",  "door", "flower", "apple",
};

/// The piece number of each thing, with the space in front. Worked out once from the tokenizer.
pub fn pieceOf(arena: Allocator, tokenizer: tokens.Tokenizer, out: []u16) !void {
    std.debug.assert(out.len == things.len);
    for (things, out) |word, *piece| {
        const with_space = try std.fmt.allocPrint(arena, " {s}", .{word});
        const got = try tokenizer.encode(arena, with_space);
        std.debug.assert(got.len == 1); // every thing above is one piece; a new one has to be checked
        piece.* = got[0];
    }
}

/// How an instruction is written. One shape for all of them, so the model has one pattern to learn.
pub fn ask(arena: Allocator, thing: []const u8) ![]const u8 {
    return std.fmt.allocPrint(arena, "Tell me about a {s}.\n", .{thing});
}
// #endregion things

// #region pairs
/// An instruction and its answer, as pieces. `from` is where the answer starts: everything before it is read and
/// not scored.
pub const Pair = struct {
    text: []const u16,
    answers: []const usize,
    from: usize,

    /// A window of exactly `run.length` pieces, the way training wants it, with the answer running to the end.
    pub fn window(pair: Pair) run.Window {
        return .{ .text = pair.text, .answers = pair.answers };
    }
};

/// Where one story ends and the next begins. The tokenizer learned the whole of "\n<|endoftext|>" as one piece, so
/// this is one number rather than the several that encoding that text fresh would give.
pub const between = [_]u16{387};

/// The stories in `pieces`, as slices of it. Nothing is copied.
pub fn split(arena: Allocator, pieces: []const u16, most: usize) ![]const []const u16 {
    var found: std.ArrayList([]const u16) = .empty;
    var at: usize = 0;
    while (at < pieces.len and found.items.len < most) {
        const next = std.mem.indexOfPos(u16, pieces, at, &between) orelse {
            // Whatever follows the last marker is a story too, even if the file stopped in the middle of it.
            try found.append(arena, pieces[at..]);
            break;
        };
        if (next > at) try found.append(arena, pieces[at..next]);
        at = next + between.len;
    }
    return found.items;
}

/// Which thing a story is about: the first of `pieces` it contains, or none. A story that names two is skipped,
/// because an instruction asking for one of them would have a right answer that mentions the other just as much.
pub fn about(story: []const u16, wanted: []const u16) ?usize {
    var only: ?usize = null;
    for (wanted, 0..) |piece, which| {
        if (std.mem.indexOfScalar(u16, story, piece) == null) continue;
        if (only != null) return null;
        only = which;
    }
    return only;
}

/// Turns stories into instruction-and-answer examples, each exactly `run.length` pieces long.
///
/// A pair is thrown away unless the whole instruction and at least `least` pieces of story fit, so that every
/// example scores a fair amount of answer.
pub fn make(
    arena: Allocator,
    tokenizer: tokens.Tokenizer,
    stories: []const []const u16,
    wanted: []const u16,
    least: usize,
) ![]const Pair {
    var pairs: std.ArrayList(Pair) = .empty;
    for (stories) |story| {
        const which = about(story, wanted) orelse continue;
        const asked = try tokenizer.encode(arena, try ask(arena, things[which]));
        if (asked.len + least + 1 > run.length) continue;

        const room = run.length + 1 - asked.len; // one spare: the answers are the next piece at each place
        const taken = @min(story.len, room);
        if (taken < least) continue;
        // The thing was found in the whole story, but only this much of it is kept. If the thing is not in what
        // is kept, the example asks for a dog and shows an answer with no dog in it, which teaches the opposite
        // of what it is for. The instruction is no help here: it names the thing itself.
        if (std.mem.indexOfScalar(u16, story[0..taken], wanted[which]) == null) continue;

        const both = try arena.alloc(u16, asked.len + taken);
        @memcpy(both[0..asked.len], asked);
        @memcpy(both[asked.len..], story[0..taken]);
        if (both.len < run.length + 1) continue;

        const answers = try arena.alloc(usize, run.length);
        for (answers, both[1 .. run.length + 1]) |*answer, next| answer.* = next;
        try pairs.append(arena, .{
            .text = both[0..run.length],
            .answers = answers,
            // The last piece of the instruction is where the answer begins: that row is asked for the story's
            // first word, which is the first thing the model has to get right.
            .from = asked.len - 1,
        });
    }
    return pairs.items;
}
// #endregion pairs

// #region tune
/// One helper's share of a fine-tuning step. The only difference from `run.Share` is `costFrom`: the same reading,
/// the same slopes, scoring the answer and not the instruction.
pub const Share = struct {
    net: *const Gpt,
    pairs: []const Pair,

    pub fn rows(job: Share) usize {
        return job.pairs.len;
    }

    pub fn run(job: Share, graph: *Graph, params: []Grid) !Id {
        const own = try sentences.leaves(graph, params);
        var sum = try graph.number(0);
        for (job.pairs) |pair| {
            const scores = try job.net.scores(graph, own, pair.text);
            sum = try graph.add(sum, try graph.costFrom(scores, pair.answers, pair.from));
        }
        return graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(job.pairs.len))));
    }
};

/// One fine-tuning step over `batch` examples, taken in order from `at`.
pub fn tune(
    arena: Allocator,
    net: *Gpt,
    crew: crews.Crew(Share),
    pairs: []const Pair,
    at: usize,
    rate: f64,
    limit: f64,
) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    const each = run.batch / crew.helpers.len;
    const jobs = try scratch.allocator().alloc(Share, crew.helpers.len);
    for (jobs, 0..) |*job, j| {
        const mine = try scratch.allocator().alloc(Pair, each);
        for (mine, 0..) |*one, i| one.* = pairs[(at * run.batch + j * each + i) % pairs.len];
        job.* = .{ .net = net, .pairs = mine };
    }
    const loss = try crew.slopes(net.params, jobs);
    _ = clip(net.params, limit);
    net.optimizer.rate = rate;
    net.optimizer.step(net.params);
    return loss;
}

/// The loss on examples the tuning never learns from, in the same order every time.
pub fn checkPairs(arena: Allocator, net: *const Gpt, pairs: []const Pair, many: usize) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    var sum: f64 = 0;
    const count = @min(many, pairs.len);
    for (pairs[0..count]) |pair| {
        var graph: Graph = .{ .arena = scratch.allocator() };
        const own = try sentences.leaves(&graph, net.params);
        const cost = try graph.costFrom(try net.scores(&graph, own, pair.text), pair.answers, pair.from);
        sum += graph.at(cost).values[0];
        _ = scratch.reset(.retain_capacity);
    }
    return sum / @as(f64, @floatFromInt(count));
}
// #endregion tune

// #region test
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;

test "scoring from `from` ignores the rows before it, and sends no slope through them" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();

    const rows = 6;
    const cols = 5;
    const from = 4;
    const answers = [_]usize{ 1, 2, 3, 4, 0, 1 };

    var prng: std.Random.DefaultPrng = .init(5);
    const made: Grid = try .init(a, rows, cols);
    for (made.values) |*v| v.* = prng.random().floatNorm(f64);

    // The loss over all six rows, and over the last two only, worked out by the same code.
    var whole: Graph = .{ .arena = a };
    const all = whole.at(try whole.cost(try whole.leaf(made), &answers)).values[0];

    var part: Graph = .{ .arena = a };
    const scored = part.at(try part.costFrom(try part.leaf(made), &answers, from)).values[0];

    // The last two rows alone, as a grid of their own: the same number, if the mask is doing what it says.
    const tail: Grid = try .init(a, rows - from, cols);
    @memcpy(tail.values, made.values[from * cols ..]);
    var only: Graph = .{ .arena = a };
    const alone = only.at(try only.cost(try only.leaf(tail), answers[from..])).values[0];

    try std.testing.expectApproxEqAbs(alone, scored, 1e-12);
    try expect(@abs(all - scored) > 1e-6); // and it is not simply the same as scoring everything

    // No slope comes back through a row that was not scored.
    var back: Graph = .{ .arena = a };
    const leaf = try back.leaf(made);
    const cost = try back.costFrom(leaf, &answers, from);
    back.backward(cost);
    for (back.at(leaf).slopes[0 .. from * cols]) |slope| try expect(slope == 0);
    var moved: f64 = 0;
    for (back.at(leaf).slopes[from * cols ..]) |slope| moved += @abs(slope);
    try expect(moved > 0);
}

test "stories are split on the marker, and the marker is not in them" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const pieces = [_]u16{ 1, 2, 387, 3, 4, 5, 387, 6 };
    const got = try split(arena.allocator(), &pieces, 10);
    try expectEqual(@as(usize, 3), got.len);
    try expect(std.mem.eql(u16, got[0], &.{ 1, 2 }));
    try expect(std.mem.eql(u16, got[1], &.{ 3, 4, 5 }));
    try expect(std.mem.eql(u16, got[2], &.{6}));
    for (got) |one| try expect(std.mem.indexOf(u16, one, &between) == null);
}

test "a story naming two things is not used" {
    const wanted = [_]u16{ 700, 800, 900 };
    try expectEqual(@as(?usize, 0), about(&[_]u16{ 1, 700, 2 }, &wanted));
    try expectEqual(@as(?usize, 2), about(&[_]u16{ 900, 1 }, &wanted));
    try expectEqual(@as(?usize, null), about(&[_]u16{ 700, 800 }, &wanted)); // two: no single right answer
    try expectEqual(@as(?usize, null), about(&[_]u16{ 1, 2 }, &wanted)); // none
}

test "every pair is one window long, and its answer starts after the instruction" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();

    // A tokenizer with no pairs encodes each byte as itself, which is enough to shape a pair.
    const tokenizer: tokens.Tokenizer = .{ .pairs = &.{} };
    var wanted: [things.len]u16 = undefined;
    for (&wanted, 0..) |*piece, i| piece.* = @intCast(3000 + i);

    var story: [run.length * 2]u16 = undefined;
    for (&story, 0..) |*piece, i| piece.* = @intCast(100 + (i % 20));
    story[5] = wanted[0];

    const pairs = try make(a, tokenizer, &.{&story}, &wanted, 20);
    try expectEqual(@as(usize, 1), pairs.len);
    try expectEqual(run.length, pairs[0].text.len);
    try expectEqual(run.length, pairs[0].answers.len);
    try expect(pairs[0].from > 0 and pairs[0].from < run.length);
    // Every answer is the piece after it in the text, which is what the model is asked for.
    for (pairs[0].answers[0 .. run.length - 1], pairs[0].text[1..]) |answer, next| try expectEqual(next, answer);
}

test "a story too short to answer with is thrown away" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const tokenizer: tokens.Tokenizer = .{ .pairs = &.{} };
    var wanted: [things.len]u16 = undefined;
    for (&wanted, 0..) |*piece, i| piece.* = @intCast(3000 + i);
    const short = [_]u16{ wanted[0], 1, 2, 3 };
    const pairs = try make(arena.allocator(), tokenizer, &.{&short}, &wanted, 20);
    try expectEqual(@as(usize, 0), pairs.len);
}
// #endregion test
