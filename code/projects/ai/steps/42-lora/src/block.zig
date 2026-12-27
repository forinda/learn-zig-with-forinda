//! A transformer block: look back, then think about it. Blocks are stacked, and each works with what the ones before found.

const std = @import("std");
const Allocator = std.mem.Allocator;
const attention = @import("attention.zig");
const cache = @import("cache.zig");
const graphs = @import("graph.zig");
const places = @import("places.zig");
const recall = @import("recall.zig");
const sentences = @import("sentences.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region block
pub const Options = struct {
    size: usize = 16,
    heads: usize = 2,
    /// Without one of these, a block still works, only not as well. That's how you find out what they're good for.
    past: bool = true,
    level: bool = true,
    think: bool = true,
};

pub const Block = struct {
    options: Options,
    /// Three grids for each head and one to mix, two for levelling, and three for the small network.
    params: []Grid,

    pub fn init(arena: Allocator, random: std.Random, options: Options) !Block {
        // Each head's numbers are turned two at a time to carry word order, so a head of an odd width would leave
        // its last number unturned on the way through and its slope behind on the way back. Every shape in the
        // course divides evenly; this says so instead of quietly dropping a column.
        std.debug.assert(options.size % (2 * options.heads) == 0);
        const size = options.size;
        const params = try arena.alloc(Grid, 3 * options.heads + 6);
        for (params[0 .. 3 * options.heads]) |*param| param.* = try attention.scatter(arena, random, size, size / options.heads);
        const rest = params[3 * options.heads ..];
        rest[0] = try attention.scatter(arena, random, size, size);
        for (rest[1..3]) |*param| {
            param.* = try .init(arena, 1, size);
            @memset(param.values, 1);
        }
        rest[3] = try attention.scatter(arena, random, size, 4 * size);
        rest[4] = try .init(arena, 1, 4 * size);
        rest[5] = try attention.scatter(arena, random, 4 * size, size);
        return .{ .options = options, .params = params };
    }

    pub const Seen = struct { shares: []Id, words: Id };

    pub fn pass(block: Block, graph: *Graph, own: []const Id, words: Id) !Seen {
        const heads = block.options.heads;
        const rest = own[3 * heads ..];

        // First each word looks back.
        const before = try block.levelled(graph, words, rest[1]);
        const shares = try graph.arena.alloc(Id, heads);
        var all: Id = undefined;
        for (shares, 0..) |*share, i| {
            const seen = try places.look(graph, own[3 * i ..][0..3], before, true);
            share.* = seen.shares;
            all = if (i == 0) seen.found else try graph.join(all, seen.found);
        }
        const looked = try block.added(graph, words, try graph.dot(all, rest[0]));
        if (!block.options.think) return .{ .shares = shares, .words = looked };

        // Then it thinks about what it found, on its own.
        const inside = try graph.relu(try graph.add(try graph.dot(try block.levelled(graph, looked, rest[2]), rest[3]), rest[4]));
        return .{ .shares = shares, .words = try block.added(graph, looked, try graph.dot(inside, rest[5])) };
    }

    /// One word through the block, looking back at a store instead of at a text. `at` is where the word stands.
    pub fn passOne(block: Block, graph: *Graph, own: []const Id, word: Id, heads: []const cache.Head, at: usize) !Id {
        const many = block.options.heads;
        const rest = own[3 * many ..];

        const before = try block.levelled(graph, word, rest[1]);
        var all: Id = undefined;
        for (heads, 0..) |head, i| {
            const found = try cache.look(graph, own[3 * i ..][0..3], before, head, at, true);
            all = if (i == 0) found else try graph.join(all, found);
        }
        const looked = try block.added(graph, word, try graph.dot(all, rest[0]));
        if (!block.options.think) return looked;

        const inside = try graph.relu(try graph.add(try graph.dot(try block.levelled(graph, looked, rest[2]), rest[3]), rest[4]));
        return block.added(graph, looked, try graph.dot(inside, rest[5]));
    }

    fn levelled(block: Block, graph: *Graph, words: Id, stretch: Id) !Id {
        return if (block.options.level) graph.times(try graph.level(words), stretch) else words;
    }

    fn added(block: Block, graph: *Graph, words: Id, found: Id) !Id {
        return if (block.options.past) graph.add(words, found) else found;
    }
};
// #endregion block

// #region stack
pub const Task = enum {
    /// 4 to 10 random words, again and again.
    pattern,
    /// Each word is a number, and the sum of the last three. From 8 on, it starts again at 0.
    sums,
};

/// Blocks on top of each other. After each word, it says which one is next.
pub const Stack = struct {
    blocks: []Block,
    task: Task,
    /// A vector for each word, all blocks, and the scores.
    params: []Grid,
    optimizer: Optimizer,

    pub const words = 8;
    pub const len = 24;

    pub fn init(arena: Allocator, random: std.Random, depth: usize, task: Task, options: Options) !Stack {
        const blocks = try arena.alloc(Block, depth);
        var params: std.ArrayList(Grid) = .empty;
        try params.append(arena, try attention.scatter(arena, random, words, options.size));
        for (blocks) |*block| {
            block.* = try .init(arena, random, options);
            try params.appendSlice(arena, block.params);
        }
        try params.append(arena, try attention.scatter(arena, random, options.size, words));
        return .{ .blocks = blocks, .task = task, .params = params.items, .optimizer = try .init(arena, .adam, 0.01, params.items) };
    }

    pub const Read = struct { shares: [][]Id, scores: Id };

    pub fn read(net: *const Stack, graph: *Graph, own: []const Id, text: []const u8) !Read {
        var vectors = try graph.dot(try attention.oneHot(graph, text, words), own[0]);
        const shares = try graph.arena.alloc([]Id, net.blocks.len);
        var from: usize = 1;
        for (net.blocks, shares) |block, *share| {
            const seen = try block.pass(graph, own[from..][0..block.params.len], vectors);
            share.* = seen.shares;
            vectors = seen.words;
            from += block.params.len;
        }
        return .{ .shares = shares, .scores = try graph.dot(vectors, own[from]) };
    }

    /// Fills the text with an exercise, and returns the first word after which the next one is certain.
    pub fn fill(task: Task, random: std.Random, text: []u8) usize {
        const free = if (task == .pattern) random.intRangeAtMost(usize, 4, 10) else 3;
        for (text, 0..) |*word, i| word.* = if (i < free)
            random.uintLessThan(u8, words)
        else switch (task) {
            .pattern => text[i - free],
            .sums => (text[i - 3] + text[i - 2] + text[i - 1]) % words,
        };
        return if (task == .pattern) free else free - 1;
    }

    /// Only guesses that can be right count.
    fn guesses(net: *const Stack, graph: *Graph, own: []const Id, text: []const u8, first: usize) !Id {
        const which: Grid = try .fixed(graph.arena, text.len - 1 - first, text.len - 1);
        for (0..which.rows) |r| which.values[r * which.cols + r + first] = 1;
        return graph.dot(try graph.leaf(which), (try net.read(graph, own, text[0 .. text.len - 1])).scores);
    }

    pub fn batch(net: *Stack, scratch: *std.heap.ArenaAllocator, random: std.Random, rate: f64, done: usize, all: usize) !f64 {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const own = try sentences.leaves(&graph, net.params);
        var sum = try graph.number(0);
        for (0..16) |_| {
            const text = try graph.arena.alloc(u8, len);
            const first = fill(net.task, random, text);
            const answers = try graph.arena.alloc(usize, len - 1 - first);
            for (answers, text[first + 1 ..]) |*answer, word| answer.* = word;
            sum = try graph.add(sum, try graph.cost(try net.guesses(&graph, own, text, first), answers));
        }
        const loss = try graph.times(sum, try graph.number(1.0 / 16.0));
        graph.backward(loss);
        _ = recall.clip(net.params, 1);
        net.optimizer.rate = rate * (1 - @as(f64, @floatFromInt(done)) / @as(f64, @floatFromInt(all)));
        net.optimizer.step(net.params);
        return graph.at(loss).values[0];
    }

    pub fn right(net: *const Stack, scratch: *std.heap.ArenaAllocator, random: std.Random, many: usize) !f64 {
        var good: f64 = 0;
        var count: f64 = 0;
        for (0..many) |_| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: Graph = .{ .arena = scratch.allocator() };
            var text: [len]u8 = undefined;
            const first = fill(net.task, random, &text);
            const scores = graph.at(try net.guesses(&graph, try sentences.leaves(&graph, net.params), &text, first));
            for (0..scores.rows, text[first + 1 ..]) |r, word| {
                good += if (std.mem.findMax(f64, scores.values[r * words ..][0..words]) == word) 1 else 0;
                count += 1;
            }
        }
        return good / count;
    }
};
// #endregion stack

// #region sizes
/// How long the vector of the last word is after each block, in a network that hasn't learned anything.
pub fn lengths(arena: Allocator, random: std.Random, level: bool, out: []f64) !void {
    const net: Stack = try .init(arena, random, out.len, .pattern, .{ .level = level });
    var graph: Graph = .{ .arena = arena };
    const own = try sentences.leaves(&graph, net.params);
    var text: [Stack.len]u8 = undefined;
    _ = Stack.fill(.pattern, random, &text);
    var vectors = try graph.dot(try attention.oneHot(&graph, &text, Stack.words), own[0]);
    var from: usize = 1;
    for (net.blocks, out) |block, *length| {
        vectors = (try block.pass(&graph, own[from..][0..block.params.len], vectors)).words;
        from += block.params.len;
        const grid = graph.at(vectors);
        var sum: f64 = 0;
        for (grid.values[grid.values.len - grid.cols ..]) |v| sum += v * v;
        length.* = @sqrt(sum);
    }
}
// #endregion sizes

// #region test
test "the slopes of two blocks agree with the measured ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(33);
    const random = prng.random();
    const net: Stack = try .init(arena.allocator(), random, 2, .pattern, .{ .size = 8 });
    const text = [_]u8{ 0, 5, 2, 7, 0, 5, 2, 7 };
    const loss = struct {
        fn of(graph: *Graph, n: *const Stack, words: []const u8) !Id {
            return graph.cost(try n.guesses(graph, try sentences.leaves(graph, n.params), words, 4), &.{ 5, 2, 7 });
        }
    }.of;
    var graph: Graph = .{ .arena = arena.allocator() };
    graph.backward(try loss(&graph, &net, &text));
    for (net.params) |param| for (0..@min(20, param.values.len)) |_| {
        const i = random.uintLessThan(usize, param.values.len);
        const was = param.values[i];
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ 1e-6, -1e-6 }) |*side, move| {
            param.values[i] = was + move;
            var again: Graph = .{ .arena = arena.allocator() };
            side.* = again.at(try loss(&again, &net, &text)).values[0];
        }
        param.values[i] = was;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / 2e-6, param.slopes[i], 1e-6);
    };
}

test "a block that finds nothing passes its words on unchanged" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(33);
    const block: Block = try .init(arena.allocator(), prng.random(), .{ .size = 8 });
    // The last grid of each half decides what is added.
    @memset(block.params[3 * block.options.heads].values, 0);
    @memset(block.params[block.params.len - 1].values, 0);
    var graph: Graph = .{ .arena = arena.allocator() };
    const words = try graph.leaf(try attention.scatter(arena.allocator(), prng.random(), 5, 8));
    const seen = try block.pass(&graph, try sentences.leaves(&graph, block.params), words);
    try std.testing.expectEqualSlices(f64, graph.at(words).values, graph.at(seen.words).values);
}

test "exercises: a pattern comes again, and sums start again at 8" {
    var prng: std.Random.DefaultPrng = .init(33);
    var text: [Stack.len]u8 = undefined;
    const first = Stack.fill(.pattern, prng.random(), &text);
    try std.testing.expect(first >= 4 and first <= 10);
    try std.testing.expectEqualSlices(u8, text[0 .. text.len - first], text[first..]);
    try std.testing.expectEqual(2, Stack.fill(.sums, prng.random(), &text));
    for (3..text.len) |i| try std.testing.expectEqual((text[i - 3] + text[i - 2] + text[i - 1]) % 8, text[i]);
}

test "levelling keeps the numbers small, however many blocks there are" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(33);
    var long: [2][24]f64 = undefined;
    for (&long, [_]bool{ true, false }) |*out, level| try lengths(arena.allocator(), prng.random(), level, out);
    try std.testing.expect(long[0][23] < 100);
    try std.testing.expect(long[1][23] > 10_000);
}

test "it learns, and nobody looks ahead" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(33);
    var net: Stack = try .init(arena.allocator(), prng.random(), 1, .pattern, .{});
    const before = try net.batch(&scratch, prng.random(), 0.01, 0, 40);
    var after: f64 = 0;
    for (1..40) |done| after = try net.batch(&scratch, prng.random(), 0.01, done, 40);
    try std.testing.expect(after < before);
    var graph: Graph = .{ .arena = arena.allocator() };
    const own = try sentences.leaves(&graph, net.params);
    const four: []const u8 = &.{ 0, 1, 7, 5 };
    const long = graph.at((try net.read(&graph, own, four)).scores);
    const three: []const u8 = &.{ 0, 1, 7 };
    const short = graph.at((try net.read(&graph, own, three)).scores);
    try std.testing.expectEqualSlices(f64, short.values, long.values[0..short.values.len]);
}
// #endregion test
