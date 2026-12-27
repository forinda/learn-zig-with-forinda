//! Several small attention heads side by side. Each has its own question, so each can look for something else.

const std = @import("std");
const Allocator = std.mem.Allocator;
const attention = @import("attention.zig");
const corpus = @import("corpus.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Head = attention.Head;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region heads
pub const Heads = struct {
    count: usize,
    /// Three grids for each head, and one that mixes what they found.
    params: []Grid,

    /// All heads together are as wide as a word. So more heads means smaller ones, and not more weights.
    pub fn init(arena: Allocator, random: std.Random, size: usize, count: usize) !Heads {
        std.debug.assert(size % count == 0);
        const params = try arena.alloc(Grid, 3 * count + 1);
        for (0..count) |i| {
            const head: Head = try .init(arena, random, size, size / count);
            @memcpy(params[3 * i ..][0..3], &head.params);
        }
        params[3 * count] = try attention.scatter(arena, random, size, size);
        return .{ .count = count, .params = params };
    }

    pub const Seen = struct { shares: []Id, found: Id };

    pub fn look(heads: Heads, graph: *Graph, own: []const Id, words: Id) !Seen {
        const shares = try graph.arena.alloc(Id, heads.count);
        var all: Id = undefined;
        for (shares, 0..) |*share, i| {
            const seen = try Head.look(graph, own[3 * i ..][0..3], words);
            share.* = seen.shares;
            all = if (i == 0) seen.found else try graph.join(all, seen.found);
        }
        return .{ .shares = shares, .found = try graph.dot(all, own[3 * heads.count]) };
    }
};
// #endregion heads

// #region guesser
/// Guesses the next word of a sentence: from the word itself, and from what its heads found in the words before.
pub const Guesser = struct {
    heads: Heads,
    /// A vector for each word, then the heads, and from the result to the scores.
    params: []Grid,
    optimizer: Optimizer,

    const size = 16;

    pub fn init(arena: Allocator, random: std.Random, count: usize) !Guesser {
        const words = corpus.vocabulary.len;
        const heads: Heads = try .init(arena, random, size, count);
        const ends = [_]Grid{ try attention.scatter(arena, random, words, size), try attention.scatter(arena, random, size, words), try .init(arena, 1, words) };
        const params = try std.mem.concat(arena, Grid, &.{ ends[0..1], heads.params, ends[1..] });
        return .{ .heads = heads, .params = params, .optimizer = try .init(arena, .adam, 0.01, params) };
    }

    pub const Read = struct { shares: []Id, scores: Id };

    pub fn read(net: *const Guesser, graph: *Graph, own: []const Id, text: []const u8) !Read {
        const words = try graph.dot(try attention.oneHot(graph, text, corpus.vocabulary.len), own[0]);
        const seen = try net.heads.look(graph, own[1..], words);
        // The word itself goes past the heads, so that it doesn't get lost.
        const both = try graph.add(words, seen.found);
        return .{ .shares = seen.shares, .scores = try graph.add(try graph.dot(both, own[own.len - 2]), own[own.len - 1]) };
    }

    pub fn scores(net: *const Guesser, graph: *Graph, own: []const Id, text: []const u8) !Id {
        return (try net.read(graph, own, text)).scores;
    }
};
// #endregion guesser

// #region test
test "a single head that isn't mixed finds the same as in the last step" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(31);
    const heads: Heads = try .init(arena.allocator(), prng.random(), 6, 1);
    for (heads.params[3].values, 0..) |*w, i| w.* = if (i % 7 == 0) 1 else 0; // the identity
    var graph: Graph = .{ .arena = arena.allocator() };
    const own = try sentences.leaves(&graph, heads.params);
    const words = try graph.leaf(try attention.scatter(arena.allocator(), prng.random(), 5, 6));
    const one = graph.at((try Head.look(&graph, own[0..3], words)).found);
    const same = graph.at((try heads.look(&graph, own, words)).found);
    try std.testing.expectEqualSlices(f64, one.values, same.values);
}

test "more heads don't need more weights" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(31);
    for ([_]usize{ 1, 2, 4, 8 }) |count| {
        const heads: Heads = try .init(arena.allocator(), prng.random(), 16, count);
        try std.testing.expectEqual(4 * 16 * 16, sentences.weights(heads.params));
    }
}

test "each head asks a question of its own" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(31);
    const net: Guesser = try .init(arena.allocator(), prng.random(), 2);
    var graph: Graph = .{ .arena = arena.allocator() };
    const shares = (try net.read(&graph, try sentences.leaves(&graph, net.params), &.{ 0, 1, 11, 16 })).shares;
    try std.testing.expect(!std.mem.eql(f64, graph.at(shares[0]).values, graph.at(shares[1]).values));
}

test "the slopes of several heads agree with the measured ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(31);
    const net: Guesser = try .init(arena.allocator(), prng.random(), 4);
    try sentences.expectSlopes(arena.allocator(), &net, &.{ 0, 1, 11, 16, 2, 8 }, prng.random());
}

test "it learns, and nobody looks ahead" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(31);
    var net: Guesser = try .init(arena.allocator(), prng.random(), 2);
    for (0..100) |done| _ = try sentences.batch(&scratch, &net, prng.random(), 0.02, done, 100);
    try std.testing.expect(try sentences.judge(&scratch, &net, prng.random(), true, 100) < 2);
    var graph: Graph = .{ .arena = arena.allocator() };
    const own = try sentences.leaves(&graph, net.params);
    const long = graph.at(try net.scores(&graph, own, &.{ 0, 1, 11, 16 }));
    const short = graph.at(try net.scores(&graph, own, &.{ 0, 1, 11 }));
    try std.testing.expectEqualSlices(f64, short.values, long.values[0..short.values.len]);
}
// #endregion test
