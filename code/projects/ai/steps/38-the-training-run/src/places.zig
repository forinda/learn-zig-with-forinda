//! Where a word stands. Attention alone sees a text as a bag of words, so each place needs a mark.

const std = @import("std");
const Allocator = std.mem.Allocator;
const attention = @import("attention.zig");
const graphs = @import("graph.zig");
const recall = @import("recall.zig");
const sentences = @import("sentences.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region places
pub const Places = enum {
    /// No marks at all.
    none,
    /// A vector for each place, that is added to the word and learned like all other weights.
    learned,
    /// Questions and labels are turned, by more the later they come. There's nothing to learn.
    turned,
};

/// As in step 30, but the questions and labels may be turned first.
pub fn look(graph: *Graph, own: []const Id, words: Id, turned: bool) !attention.Head.Seen {
    var questions = try graph.dot(words, own[0]);
    var labels = try graph.dot(words, own[1]);
    if (turned) {
        questions = try graph.spin(questions);
        labels = try graph.spin(labels);
    }
    return attention.Head.weigh(graph, questions, labels, try graph.dot(words, own[2]));
}
// #endregion places

// #region echo
/// Says at each word which one stood three places before it.
pub const Echo = struct {
    places: Places,
    /// A vector for each word, the head, the scores, and a vector for each place.
    params: [6]Grid,
    optimizer: Optimizer,

    pub const words = 8;
    pub const back = 3;
    pub const trained = 24;
    const size = 16;
    const most = 96;

    pub fn init(arena: Allocator, random: std.Random, places: Places) !Echo {
        const head: attention.Head = try .init(arena, random, size, size);
        const marks = try attention.scatter(arena, random, most, size);
        for (marks.values) |*v| v.* *= @sqrt(@as(f64, most) / size); // as large as those of the words
        const params = [_]Grid{ try attention.scatter(arena, random, words, size), head.params[0], head.params[1], head.params[2], try attention.scatter(arena, random, size, words), marks };
        return .{ .places = places, .params = params, .optimizer = try .init(arena, .adam, 0.01, &params) };
    }

    pub const Read = struct { shares: Id, scores: Id };

    pub fn read(net: *const Echo, graph: *Graph, own: []const Id, text: []const u8) !Read {
        var vectors = try graph.dot(try attention.oneHot(graph, text, words), own[0]);
        if (net.places == .learned) vectors = try graph.add(vectors, try graph.dot(try firstRows(graph, text.len), own[5]));
        const seen = try look(graph, own[1..4], vectors, net.places == .turned);
        return .{ .shares = seen.shares, .scores = try graph.dot(seen.found, own[4]) };
    }

    /// Picks the vector of place 0 for the first word, that of place 1 for the second, and so on.
    fn firstRows(graph: *Graph, many: usize) !Id {
        const which: Grid = try .fixed(graph.arena, many, most);
        for (0..many) |t| which.values[t * most + t] = 1;
        return graph.leaf(which);
    }

    /// The scores from the fourth word on, since the first three have nothing to say.
    fn guesses(net: *const Echo, graph: *Graph, own: []const Id, text: []const u8) !Id {
        const which: Grid = try .fixed(graph.arena, text.len - back, text.len);
        for (0..which.rows) |r| which.values[r * which.cols + r + back] = 1;
        return graph.dot(try graph.leaf(which), (try net.read(graph, own, text)).scores);
    }

    pub fn batch(net: *Echo, scratch: *std.heap.ArenaAllocator, random: std.Random, done: usize, all: usize) !f64 {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const own = try sentences.leaves(&graph, &net.params);
        var sum = try graph.number(0);
        for (0..16) |_| {
            const text = try graph.arena.alloc(u8, trained);
            const answers = try graph.arena.alloc(usize, trained - back);
            for (text) |*word| word.* = random.uintLessThan(u8, words);
            for (answers, text[0..answers.len]) |*answer, word| answer.* = word;
            sum = try graph.add(sum, try graph.cost(try net.guesses(&graph, own, text), answers));
        }
        const loss = try graph.times(sum, try graph.number(1.0 / 16.0));
        graph.backward(loss);
        _ = recall.clip(&net.params, 1);
        net.optimizer.rate = 0.01 * (1 - @as(f64, @floatFromInt(done)) / @as(f64, @floatFromInt(all)));
        net.optimizer.step(&net.params);
        return graph.at(loss).values[0];
    }

    /// The part of right answers in texts of this length, from the fourth word on.
    pub fn right(net: *const Echo, scratch: *std.heap.ArenaAllocator, random: std.Random, len: usize) !f64 {
        var count: f64 = 0;
        for (0..50) |_| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: Graph = .{ .arena = scratch.allocator() };
            const text = try graph.arena.alloc(u8, len);
            for (text) |*word| word.* = random.uintLessThan(u8, words);
            const scores = graph.at(try net.guesses(&graph, try sentences.leaves(&graph, &net.params), text));
            for (0..scores.rows) |r| {
                const said = std.mem.findMax(f64, scores.values[r * words ..][0..words]);
                count += if (said == text[r]) 1 else 0;
            }
        }
        return count / @as(f64, @floatFromInt(50 * (len - back)));
    }
};
// #endregion echo

// #region test
/// What the last word gets to know from a text.
fn lastScores(net: *const Echo, arena: Allocator, text: []const u8) ![]const f64 {
    var graph: Graph = .{ .arena = arena };
    const read = try net.read(&graph, try sentences.leaves(&graph, &net.params), text);
    return graph.at(try attention.last(&graph, read.scores)).values;
}

test "without marks, the order of the earlier words makes no difference" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(32);
    for (std.enums.values(Places)) |places| {
        const net: Echo = try .init(arena.allocator(), prng.random(), places);
        const one = try lastScores(&net, arena.allocator(), &.{ 1, 2, 3, 4, 7 });
        const other = try lastScores(&net, arena.allocator(), &.{ 3, 1, 4, 2, 7 });
        var most: f64 = 0;
        for (one, other) |a, b| most = @max(most, @abs(a - b));
        try std.testing.expect(if (places == .none) most < 1e-12 else most > 1e-3);
    }
}

test "after turning, only the distance counts" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(32);
    // The same question and the same label at each of ten places.
    var turned: [2]Grid = undefined;
    var graph: Graph = .{ .arena = arena.allocator() };
    for (&turned) |*grid| {
        const same = try attention.scatter(arena.allocator(), prng.random(), 10, 6);
        for (1..10) |t| @memcpy(same.values[6 * t ..][0..6], same.values[0..6]);
        grid.* = graph.at(try graph.spin(try graph.leaf(same)));
    }
    var fits: [10]f64 = undefined;
    for (&fits, 0..) |*sum, t| {
        sum.* = 0;
        if (t >= 3) for (turned[0].values[6 * t ..][0..6], turned[1].values[6 * (t - 3) ..][0..6]) |q, l| {
            sum.* += q * l;
        };
    }
    for (fits[4..]) |fit| try std.testing.expectApproxEqAbs(fits[3], fit, 1e-12);
}

test "turned places work in longer texts, and learned ones don't" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    for ([_]Places{ .learned, .turned }) |places| {
        var prng: std.Random.DefaultPrng = .init(32);
        var net: Echo = try .init(arena.allocator(), prng.random(), places);
        for (0..150) |done| _ = try net.batch(&scratch, prng.random(), done, 150);
        try std.testing.expect(try net.right(&scratch, prng.random(), Echo.trained) > 0.95);
        const longer = try net.right(&scratch, prng.random(), 2 * Echo.trained);
        try std.testing.expect(if (places == .turned) longer > 0.9 else longer < 0.7);
    }
}
// #endregion test
