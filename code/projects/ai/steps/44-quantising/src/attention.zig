//! Attention: each word looks back at all the words before it, and takes what it needs from them.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const recall = @import("recall.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

/// Random weights, small enough that a sum of `cols` of them stays near 1.
pub fn scatter(arena: Allocator, random: std.Random, rows: usize, cols: usize) !Grid {
    const grid: Grid = try .init(arena, rows, cols);
    for (grid.values) |*w| w.* = random.floatNorm(f64) / @sqrt(@as(f64, @floatFromInt(rows)));
    return grid;
}

// #region head
pub const Head = struct {
    /// What a word asks for, what it has to offer, and what it hands over.
    params: [3]Grid,

    pub fn init(arena: Allocator, random: std.Random, size: usize, own: usize) !Head {
        var params: [3]Grid = undefined;
        for (&params) |*param| param.* = try scatter(arena, random, size, own);
        return .{ .params = params };
    }

    pub const Seen = struct {
        /// A row for each word: how much it takes from each word before it, and from itself.
        shares: Id,
        /// What it got from them.
        found: Id,
    };

    /// `words` has a row for each word of one text, and `own` has the three grids.
    pub fn look(graph: *Graph, own: []const Id, words: Id) !Seen {
        return weigh(graph, try graph.dot(words, own[0]), try graph.dot(words, own[1]), try graph.dot(words, own[2]));
    }

    /// The second half, for questions, labels and values that are ready.
    pub fn weigh(graph: *Graph, questions: Id, labels: Id, values: Id) !Seen {
        // How well does each question fit each label? Long arrows would make the scores too large, so they're divided.
        const fits = try graph.dot(questions, try graph.turn(labels));
        const shares = try graph.soft(try shrink(graph, fits, @floatFromInt(graph.at(labels).cols)));
        return .{ .shares = shares, .found = try graph.dot(shares, values) };
    }
};

/// Divides all numbers by the root of `size`.
fn shrink(graph: *Graph, a: Id, size: f64) !Id {
    const factors: Grid = try .init(graph.arena, 1, graph.at(a).cols);
    @memset(factors.values, 1 / @sqrt(size));
    return graph.times(a, try graph.leaf(factors));
}
// #endregion head

// #region rows
/// A row for each word, with a single 1. Times the first grid of weights, that picks a vector for each.
/// A row for each word, with a 1 in its own column. `text` is a list of word numbers, stored as bytes while the
/// vocabulary is small and as 16-bit numbers once it isn't; nothing else about it changes.
pub fn oneHot(graph: *Graph, text: anytype, words: usize) !Id {
    const grid: Grid = try .fixed(graph.arena, text.len, words);
    for (text, 0..) |word, t| grid.values[t * words + word] = 1;
    return graph.leaf(grid);
}

/// Only the last row.
pub fn last(graph: *Graph, a: Id) !Id {
    const rows = graph.at(a).rows;
    const which: Grid = try .fixed(graph.arena, 1, rows);
    which.values[rows - 1] = 1;
    return graph.dot(try graph.leaf(which), a);
}
// #endregion rows

// #region finder
/// The test from the last step, with attention in place of a memory.
pub const Finder = struct {
    /// A vector for each word, the three grids of the head, and from what it found to the scores.
    params: [5]Grid,
    optimizer: Optimizer,
    /// How many batches in a row had a loss below 0.1.
    streak: usize = 0,

    pub const vocabulary = recall.question + 1;
    const size = 16;

    pub fn init(arena: Allocator, random: std.Random) !Finder {
        const words = try scatter(arena, random, vocabulary, size);
        const head: Head = try .init(arena, random, size, size);
        const params = [_]Grid{ words, head.params[0], head.params[1], head.params[2], try scatter(arena, random, size, vocabulary) };
        return .{ .params = params, .optimizer = try .init(arena, .adam, 0.01, &params) };
    }

    pub const Read = struct { own: [5]Id, vectors: Id, seen: Head.Seen, scores: Id };

    pub fn read(finder: *const Finder, graph: *Graph, text: []const u8) !Read {
        var own: [5]Id = undefined;
        for (&own, finder.params) |*id, param| id.* = try graph.leaf(param);
        const vectors = try graph.dot(try oneHot(graph, text, vocabulary), own[0]);
        const seen = try Head.look(graph, own[1..4], vectors);
        return .{ .own = own, .vectors = vectors, .seen = seen, .scores = try graph.dot(seen.found, own[4]) };
    }

    /// 16 texts, each with one guess at the end, exactly as in the last step.
    pub fn batch(finder: *Finder, scratch: *std.heap.ArenaAllocator, random: std.Random, distance: usize) !f64 {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        var sum = try graph.number(0);
        for (0..16) |_| {
            const text = try graph.arena.alloc(u8, distance + 1);
            recall.fill(random, text);
            const answer = try graph.arena.alloc(usize, 1);
            answer[0] = text[0];
            const guess = try last(&graph, (try finder.read(&graph, text)).scores);
            sum = try graph.add(sum, try graph.cost(guess, answer));
        }
        const cost = try graph.times(sum, try graph.number(1.0 / 16.0));
        graph.backward(cost);
        _ = recall.clip(&finder.params, 1);
        finder.optimizer.step(&finder.params);
        const loss = graph.at(cost).values[0];
        finder.streak = if (loss < 0.1) finder.streak + 1 else 0;
        return loss;
    }

    pub fn learn(finder: *Finder, scratch: *std.heap.ArenaAllocator, random: std.Random, distance: usize, most: usize) !?usize {
        for (0..most) |done| {
            _ = try finder.batch(scratch, random, distance);
            if (finder.streak == 20) return done + 1;
        }
        return null;
    }

    /// How many of 200 new texts it gets right. Guessing gets 50.
    pub fn right(finder: *const Finder, scratch: *std.heap.ArenaAllocator, random: std.Random, distance: usize) !usize {
        var count: usize = 0;
        for (0..200) |_| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: Graph = .{ .arena = scratch.allocator() };
            const text = try graph.arena.alloc(u8, distance + 1);
            recall.fill(random, text);
            const guess = graph.at(try last(&graph, (try finder.read(&graph, text)).scores));
            count += @intFromBool(std.mem.findMax(f64, guess.values) == text[0]);
        }
        return count;
    }
};
// #endregion finder

// #region arrives
/// Of the slope at what the last word found, how much arrives at the first word?
pub fn arrives(scratch: *std.heap.ArenaAllocator, finder: *const Finder, text: []const u8) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const seen = try finder.read(&graph, text);
    graph.backward(try graph.cost(try last(&graph, seen.scores), &.{text[0]}));
    const found = graph.at(seen.seen.found);
    const ends = [_][]const f64{ graph.at(seen.vectors).slopes[0..Finder.size], found.slopes[found.slopes.len - Finder.size ..] };
    var sizes: [2]f64 = @splat(0);
    for (&sizes, ends) |*size, slopes| for (slopes) |slope| {
        size.* += slope * slope;
    };
    for (finder.params) |param| @memset(param.slopes, 0); // nobody learns from this
    return @sqrt(sizes[0] / sizes[1]);
}
// #endregion arrives

// #region test
test "a later word changes nothing for the earlier ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(30);
    const finder: Finder = try .init(arena.allocator(), prng.random());
    var graph: Graph = .{ .arena = arena.allocator() };
    const here: []const u8 = &.{ 2, 5, 4, 7, 8 };
    const one = graph.at((try finder.read(&graph, here)).scores);
    const there: []const u8 = &.{ 2, 5, 4, 1, 8 };
    const other = graph.at((try finder.read(&graph, there)).scores);
    const same = 3 * Finder.vocabulary;
    try std.testing.expectEqualSlices(f64, one.values[0..same], other.values[0..same]);
    try std.testing.expect(!std.mem.eql(f64, one.values[same..], other.values[same..]));
}

test "the slopes of a head agree with the measured ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(30);
    const finder: Finder = try .init(arena.allocator(), prng.random());
    const text = [_]u8{ 2, 5, 4, 7, 8 };
    const answers = [_]usize{ 2, 2, 0, 1, 2 };
    var graph: Graph = .{ .arena = arena.allocator() };
    graph.backward(try graph.cost((try finder.read(&graph, &text)).scores, &answers));
    for (finder.params) |param| for (param.values, param.slopes) |*w, slope| {
        const was = w.*;
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ 1e-5, -1e-5 }) |*side, move| {
            w.* = was + move;
            var again: Graph = .{ .arena = arena.allocator() };
            side.* = again.at(try again.cost((try finder.read(&again, &text)).scores, &answers)).values[0];
        }
        w.* = was;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / 2e-5, slope, 1e-8);
    };
}

test "it learns to recall a word from 30 steps ago" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(30);
    var finder: Finder = try .init(arena.allocator(), prng.random());
    try std.testing.expect(try finder.learn(&scratch, prng.random(), 30, 300) != null);
    try std.testing.expect(try finder.right(&scratch, prng.random(), 30) > 190);
}
// #endregion test
