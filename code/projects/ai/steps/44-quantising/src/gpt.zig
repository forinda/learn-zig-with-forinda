//! A tiny GPT: words become vectors, blocks work on them one after another, and at the end there's a score for each next word.

const std = @import("std");
const Allocator = std.mem.Allocator;
const attention = @import("attention.zig");
const corpus = @import("corpus.zig");
const blocks = @import("block.zig");
const cache = @import("cache.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const Block = blocks.Block;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region gpt
pub const Gpt = struct {
    blocks: []Block,
    /// A vector for each word, all blocks, one last levelling, and the scores.
    params: []Grid,
    optimizer: Optimizer,

    pub const Options = struct { words: usize = corpus.vocabulary.len, size: usize = 16, heads: usize = 2, depth: usize = 2 };

    pub fn init(arena: Allocator, random: std.Random, options: Options) !Gpt {
        const stack = try arena.alloc(Block, options.depth);
        var params: std.ArrayList(Grid) = .empty;
        try params.append(arena, try attention.scatter(arena, random, options.words, options.size));
        for (stack) |*block| {
            block.* = try .init(arena, random, .{ .size = options.size, .heads = options.heads });
            try params.appendSlice(arena, block.params);
        }
        const stretch: Grid = try .init(arena, 1, options.size);
        @memset(stretch.values, 1);
        try params.append(arena, stretch);
        // All scores start at 0, so at first each word is equally likely.
        try params.append(arena, try .init(arena, options.size, options.words));
        return .{ .blocks = stack, .params = params.items, .optimizer = try .init(arena, .adam, 0.01, params.items) };
    }

    pub const Read = struct { shares: [][]Id, scores: Id };

    pub fn read(gpt: *const Gpt, graph: *Graph, own: []const Id, text: anytype) !Read {
        var words = try graph.dot(try attention.oneHot(graph, text, gpt.params[0].rows), own[0]);
        const shares = try graph.arena.alloc([]Id, gpt.blocks.len);
        var from: usize = 1;
        for (gpt.blocks, shares) |block, *share| {
            const seen = try block.pass(graph, own[from..][0..block.params.len], words);
            share.* = seen.shares;
            words = seen.words;
            from += block.params.len;
        }
        const levelled = try graph.times(try graph.level(words), own[from]);
        return .{ .shares = shares, .scores = try graph.dot(levelled, own[from + 1]) };
    }

    pub fn scores(gpt: *const Gpt, graph: *Graph, own: []const Id, text: anytype) !Id {
        return (try gpt.read(graph, own, text)).scores;
    }

    /// The scores for one word, with every word before it read from the store rather than worked out again.
    /// `store.used` says where this word stands, and it goes up by one.
    pub fn scoresOne(gpt: *const Gpt, graph: *Graph, own: []const Id, word: usize, kept: *cache.Cache) !Id {
        const at = kept.used;
        std.debug.assert(at < kept.room);
        const one = [_]u16{@intCast(word)};
        var words = try graph.dot(try attention.oneHot(graph, &one, gpt.params[0].rows), own[0]);
        var from: usize = 1;
        var head: usize = 0;
        for (gpt.blocks) |block| {
            words = try block.passOne(graph, own[from..][0..block.params.len], words, kept.heads[head..][0..block.options.heads], at);
            from += block.params.len;
            head += block.options.heads;
        }
        kept.used = at + 1;
        const levelled = try graph.times(try graph.level(words), own[from]);
        return graph.dot(levelled, own[from + 1]);
    }

    /// A store big enough for this model: one head's worth for every head of every block.
    pub fn store(gpt: *const Gpt, allocator: std.mem.Allocator, room: usize) !cache.Cache {
        var many: usize = 0;
        for (gpt.blocks) |block| many += block.options.heads;
        const size = gpt.blocks[0].options.size / gpt.blocks[0].options.heads;
        return cache.Cache.init(allocator, many, room, size);
    }
};
// #endregion gpt

// #region by-heart
/// The first sentences that come, all different.
pub fn few(random: std.Random, list: []corpus.Sentence) void {
    for (list, 0..) |*sentence, i| {
        sentence.* = again: while (true) {
            const next = corpus.draw(random, false);
            for (list[0..i]) |old| if (std.meta.eql(old, next)) continue :again;
            break next;
        };
    }
}

/// The smallest loss for someone who knows these sentences by heart, and only has to guess which one it is. Each word
/// of a short sentence counts for more, so at a fork the best guess leans towards the shorter ones.
pub fn heartFloor(list: []const corpus.Sentence) f64 {
    var all: f64 = 0;
    for (list) |sentence| all += 1 / @as(f64, @floatFromInt(sentence.len + 1));
    var sum: f64 = 0;
    for (list) |sentence| {
        const counts = 1 / @as(f64, @floatFromInt(sentence.len + 1));
        sum += counts * @log(all / counts);
    }
    return sum / @as(f64, @floatFromInt(list.len));
}
// #endregion by-heart

// #region peeker
/// A mistake, on purpose: at each place, it already gets the word that it should guess.
pub const Peeker = struct {
    gpt: Gpt,
    params: []Grid,
    optimizer: Optimizer,

    pub fn init(gpt: Gpt) Peeker {
        return .{ .gpt = gpt, .params = gpt.params, .optimizer = gpt.optimizer };
    }

    pub fn scores(net: *const Peeker, graph: *Graph, own: []const Id, text: []const u8) !Id {
        const shifted = try graph.arena.alloc(u8, text.len);
        @memcpy(shifted[0 .. text.len - 1], text[1..]);
        shifted[text.len - 1] = corpus.edge;
        return net.gpt.scores(graph, own, shifted);
    }
};
// #endregion peeker

// #region test
test "at first, each word is equally likely" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(34);
    const gpt: Gpt = try .init(arena.allocator(), prng.random(), .{});
    try std.testing.expectApproxEqAbs(@log(24.0), try sentences.judge(&scratch, &gpt, prng.random(), true, 10), 1e-12);
    try std.testing.expectEqual(7120, sentences.weights(gpt.params));
}

test "nobody looks ahead" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(34);
    const gpt: Gpt = try .init(arena.allocator(), prng.random(), .{});
    gpt.params[gpt.params.len - 1] = try attention.scatter(arena.allocator(), prng.random(), 16, 24);
    var graph: Graph = .{ .arena = arena.allocator() };
    const own = try sentences.leaves(&graph, gpt.params);
    const words: []const u8 = &.{ 0, 1, 8, 16, 2 };
    const one = graph.at(try gpt.scores(&graph, own, words));
    const changed: []const u8 = &.{ 0, 1, 8, 20, 12 };
    const other = graph.at(try gpt.scores(&graph, own, changed));
    try std.testing.expectEqualSlices(f64, one.values[0 .. 3 * 24], other.values[0 .. 3 * 24]);
    try std.testing.expect(!std.mem.eql(f64, one.values[3 * 24 ..], other.values[3 * 24 ..]));
}

test "all slopes agree with the measured ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(34);
    const gpt: Gpt = try .init(arena.allocator(), prng.random(), .{ .size = 8 });
    // With scores of 0, nothing before them would have a slope.
    gpt.params[gpt.params.len - 1] = try attention.scatter(arena.allocator(), prng.random(), 8, 24);
    try sentences.expectSlopes(arena.allocator(), &gpt, &.{ 0, 1, 8, 16, 1 }, prng.random());
}

test "it learns a few sentences by heart, but can't know which one comes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(34);
    var gpt: Gpt = try .init(arena.allocator(), prng.random(), .{ .size = 8, .depth = 1 });
    var list: [2]corpus.Sentence = undefined;
    few(prng.random(), &list);
    var loss: f64 = 0;
    for (0..150) |_| loss = try sentences.study(&scratch, &gpt, &list, 0.02);
    try std.testing.expect(loss >= heartFloor(&list));
    try std.testing.expect(loss < heartFloor(&list) + 0.02);
}
// #endregion test
