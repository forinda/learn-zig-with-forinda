//! A network with a memory: it reads one word after another, and after each one it guesses the next.

const std = @import("std");
const Allocator = std.mem.Allocator;
const corpus = @import("corpus.zig");
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region recurrent
pub const Recurrent = struct {
    /// What a word does to the memory, what the old memory does to the new one, a bias, and from the memory to the scores.
    params: []Grid,

    pub fn init(arena: Allocator, random: std.Random, words: usize, size: usize) !Recurrent {
        const params = try arena.alloc(Grid, 5);
        for (params, [_][2]usize{ .{ words, size }, .{ size, size }, .{ 1, size }, .{ size, words }, .{ 1, words } }) |*param, shape| {
            param.* = try .init(arena, shape[0], shape[1]);
            const spread = 1 / @sqrt(@as(f64, @floatFromInt(size)));
            if (shape[0] > 1) for (param.values) |*w| {
                w.* = spread * random.floatNorm(f64);
            };
        }
        return .{ .params = params };
    }

    /// The same five grids are used for every word, so they go into the graph only once.
    pub fn leaves(net: Recurrent, graph: *Graph) ![5]Id {
        var ids: [5]Id = undefined;
        for (&ids, net.params) |*id, param| id.* = try graph.leaf(param);
        return ids;
    }

    /// An empty memory, a row for each text.
    pub fn empty(net: Recurrent, graph: *Graph, texts: usize) !Id {
        return graph.leaf(try .init(graph.arena, texts, net.params[1].rows));
    }

    /// Reads one word of each text: new memory = tanh(word W + old memory U + b).
    pub fn read(net: Recurrent, graph: *Graph, own: [5]Id, memory: Id, words: []const u8) !Id {
        const inputs: Grid = try .fixed(graph.arena, words.len, net.params[0].rows);
        @memset(inputs.values, 0);
        for (words, 0..) |word, text| inputs.values[text * inputs.cols + word] = 1;
        const new = try graph.dot(try graph.leaf(inputs), own[0]);
        const old = try graph.dot(memory, own[1]);
        return graph.tanh(try graph.add(try graph.add(new, old), own[2]));
    }

    /// A score for each word that could come next.
    pub fn scores(_: Recurrent, graph: *Graph, own: [5]Id, memory: Id) !Id {
        return graph.add(try graph.dot(memory, own[3]), own[4]);
    }

    // #region cost
    /// The average loss over all words but the first: each is guessed from those before it. `texts` has a row for each text.
    pub fn cost(net: Recurrent, graph: *Graph, texts: []const []const u8) !Id {
        const own = try net.leaves(graph);
        var memory = try net.empty(graph, texts.len);
        var sum = try graph.number(0);
        const steps = texts[0].len - 1;
        for (0..steps) |t| {
            const words = try graph.arena.alloc(u8, texts.len);
            const next = try graph.arena.alloc(usize, texts.len);
            for (texts, words, next) |text, *word, *answer| {
                word.* = text[t];
                answer.* = text[t + 1];
            }
            memory = try net.read(graph, own, memory, words);
            sum = try graph.add(sum, try graph.cost(try net.scores(graph, own, memory), next));
        }
        return graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(steps))));
    }
    // #endregion cost
};
// #endregion recurrent

// #region stream
/// Sentences one after another, with an edge before each: the dot. It stops when the text is full, even within a sentence.
pub fn stream(random: std.Random, held_out: bool, text: []u8) void {
    var at: usize = 0;
    while (at < text.len) {
        text[at] = corpus.edge;
        const sentence = corpus.draw(random, held_out);
        const some = @min(sentence.len, text.len - at - 1);
        @memcpy(text[at + 1 ..][0..some], sentence.words[0..some]);
        at += some + 1;
    }
}
// #endregion stream

// #region writer
/// Reads and writes one word at a time, without any slopes. The memory is all it keeps of the words before.
pub const Reader = struct {
    net: Recurrent,
    memory: []f64,
    next: []f64,

    pub fn init(arena: Allocator, net: Recurrent) !Reader {
        const size = net.params[1].rows;
        const both = try arena.alloc(f64, 2 * size);
        @memset(both, 0);
        return .{ .net = net, .memory = both[0..size], .next = both[size..] };
    }

    /// The probability of each word to come after this one.
    pub fn read(reader: *Reader, word: u8, chances: []f64) void {
        const p = reader.net.params;
        const size = reader.memory.len;
        for (reader.next, 0..) |*new, k| {
            var sum = p[0].values[word * size + k] + p[2].values[k];
            for (reader.memory, 0..) |old, j| sum += old * p[1].values[j * size + k];
            new.* = std.math.tanh(sum);
        }
        std.mem.swap([]f64, &reader.memory, &reader.next);
        var all: f64 = 0;
        for (chances, 0..) |*chance, w| {
            var sum = p[4].values[w];
            for (reader.memory, 0..) |v, k| sum += v * p[3].values[k * chances.len + w];
            chance.* = @exp(sum);
            all += chance.*;
        }
        for (chances) |*chance| chance.* /= all;
    }
};

/// Picks a place as often as its chance says.
pub fn pick(chances: []const f64, at: f64) u8 {
    var left = at;
    for (chances, 0..) |chance, i| {
        left -= chance;
        if (left < 0) return @intCast(i);
    }
    return @intCast(chances.len - 1); // rounding can leave a crumb
}

/// One new sentence. It ends with a dot, or when it's longer than any that the grammar has.
pub fn write(reader: *Reader, random: std.Random, buffer: *[corpus.longest + 1]u8) []const u8 {
    @memset(reader.memory, 0);
    var chances: [corpus.vocabulary.len]f64 = undefined;
    var word: u8 = corpus.edge;
    for (buffer, 0..) |*out, len| {
        reader.read(word, &chances);
        word = pick(&chances, random.float(f64));
        if (word == corpus.edge) return buffer[0..len];
        out.* = word;
    }
    return buffer;
}
// #endregion writer

// #region study
/// Learns from many short streams at once, and takes smaller and smaller steps.
pub const Study = struct {
    net: Recurrent,
    optimizer: Optimizer,
    texts: [16][]u8,
    batches: usize,
    done: usize = 0,

    /// Each text has 32 words, so the network never looks back further than 31.
    pub fn init(arena: Allocator, random: std.Random, size: usize, batches: usize) !Study {
        const net: Recurrent = try .init(arena, random, corpus.vocabulary.len, size);
        var texts: [16][]u8 = undefined;
        for (&texts) |*text| text.* = try arena.alloc(u8, 32);
        return .{ .net = net, .optimizer = try .init(arena, .adam, 0.02, net.params), .texts = texts, .batches = batches };
    }

    pub fn batch(study: *Study, scratch: *std.heap.ArenaAllocator, random: std.Random) !f64 {
        defer _ = scratch.reset(.retain_capacity);
        for (study.texts) |text| stream(random, false, text);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const loss = try study.net.cost(&graph, &study.texts);
        graph.backward(loss);
        study.optimizer.rate = 0.02 * (1 - @as(f64, @floatFromInt(study.done)) / @as(f64, @floatFromInt(study.batches)));
        study.optimizer.step(study.net.params);
        study.done += 1;
        return graph.at(loss).values[0];
    }
};

/// The average loss for each next word, in `many` sentences.
pub fn judge(reader: *Reader, random: std.Random, held_out: bool, many: usize) f64 {
    var chances: [corpus.vocabulary.len]f64 = undefined;
    var sum: f64 = 0;
    var words: f64 = 0;
    for (0..many) |_| {
        const sentence = corpus.draw(random, held_out);
        @memset(reader.memory, 0);
        var word: u8 = corpus.edge;
        for (0..sentence.len + 1) |i| {
            reader.read(word, &chances);
            word = sentence.at(@intCast(i));
            sum -= @log(chances[word]);
            words += 1;
        }
    }
    return sum / words;
}

/// How many of a thousand new sentences the grammar allows.
pub fn allowed(reader: *Reader, random: std.Random) usize {
    var buffer: [corpus.longest + 1]u8 = undefined;
    var count: usize = 0;
    for (0..1000) |_| count += @intFromBool(corpus.allows(write(reader, random, &buffer)));
    return count;
}
// #endregion study

// #region influence
/// It reads `words`, and guesses `answer`. How large is the slope at the memory after each of the words? That's how much a change
/// back then would still matter now.
pub fn influence(arena: Allocator, net: Recurrent, words: []const u8, answer: u8) ![]f64 {
    var graph: Graph = .{ .arena = arena };
    const own = try net.leaves(&graph);
    var memory = try net.empty(&graph, 1);
    const memories = try arena.alloc(Id, words.len);
    for (words, memories) |word, *id| {
        memory = try net.read(&graph, own, memory, &.{word});
        id.* = memory;
    }
    graph.backward(try graph.cost(try net.scores(&graph, own, memory), &.{answer}));
    const out = try arena.alloc(f64, words.len);
    for (out, memories) |*size, id| {
        size.* = 0;
        for (graph.at(id).slopes) |slope| size.* += slope * slope;
        size.* = @sqrt(size.*);
    }
    for (net.params) |param| @memset(param.slopes, 0); // nobody learns from this
    return out;
}
// #endregion influence

// #region test
test "slopes through time agree with the measured ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(28);
    const net: Recurrent = try .init(arena.allocator(), prng.random(), 4, 3);
    const texts = [_][]const u8{ &.{ 0, 1, 2, 3, 1, 0 }, &.{ 0, 3, 3, 2, 0, 1 } };
    var graph: Graph = .{ .arena = arena.allocator() };
    graph.backward(try net.cost(&graph, &texts));
    for (net.params) |param| for (param.values, param.slopes) |*w, slope| {
        const was = w.*;
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ 1e-5, -1e-5 }) |*side, move| {
            w.* = was + move;
            var again: Graph = .{ .arena = arena.allocator() };
            side.* = again.at(try net.cost(&again, &texts)).values[0];
        }
        w.* = was;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / 2e-5, slope, 1e-8);
    };
}

test "the reader gives the same chances as the graph" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(28);
    const net: Recurrent = try .init(arena.allocator(), prng.random(), 4, 3);
    var reader: Reader = try .init(arena.allocator(), net);
    var graph: Graph = .{ .arena = arena.allocator() };
    const own = try net.leaves(&graph);
    var memory = try net.empty(&graph, 1);
    for ([_]u8{ 0, 2, 2, 1, 3 }) |word| {
        var chances: [4]f64 = undefined;
        reader.read(word, &chances);
        memory = try net.read(&graph, own, memory, &.{word});
        const scores = graph.at(try net.scores(&graph, own, memory)).values;
        for (chances, 0..) |chance, w| try std.testing.expectApproxEqAbs(graphs.share(scores, w), chance, 1e-12);
    }
}

test "the first word still matters five words later" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(28);
    const net: Recurrent = try .init(arena.allocator(), prng.random(), 4, 3);
    var last: [2][4]f64 = undefined;
    for (&last, [_]u8{ 1, 2 }) |*chances, first| {
        var reader: Reader = try .init(arena.allocator(), net);
        for ([_]u8{ first, 0, 0, 0, 0, 0 }) |word| reader.read(word, chances);
    }
    try std.testing.expect(@abs(last[0][0] - last[1][0]) > 1e-6);
}

test "it learns, and writes better sentences than at the start" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(28);
    var study: Study = try .init(arena.allocator(), prng.random(), 8, 100);
    var reader: Reader = try .init(arena.allocator(), study.net);
    const before = judge(&reader, prng.random(), true, 100);
    for (0..100) |_| _ = try study.batch(&scratch, prng.random());
    try std.testing.expect(judge(&reader, prng.random(), true, 100) < before - 1);
}

test "the influence of the last word is the slope at the scores, sent back once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(28);
    const net: Recurrent = try .init(arena.allocator(), prng.random(), 4, 3);
    const sizes = try influence(arena.allocator(), net, &.{ 0, 1, 2 }, 3);
    try std.testing.expectEqual(3, sizes.len);
    // By hand: at the scores the slope is p, and p - 1 for the right answer.
    var reader: Reader = try .init(arena.allocator(), net);
    var p: [4]f64 = undefined;
    for ([_]u8{ 0, 1, 2 }) |word| reader.read(word, &p);
    p[3] -= 1;
    var sum: f64 = 0;
    for (0..3) |k| {
        var slope: f64 = 0;
        for (p, 0..) |v, w| slope += v * net.params[3].values[k * 4 + w];
        sum += slope * slope;
    }
    try std.testing.expectApproxEqAbs(@sqrt(sum), sizes[2], 1e-12);
}

test "a stream is whole sentences, with an edge before each" {
    var prng: std.Random.DefaultPrng = .init(28);
    var text: [200]u8 = undefined;
    stream(prng.random(), false, &text);
    try std.testing.expectEqual(corpus.edge, text[0]);
    var sentences = std.mem.splitScalar(u8, text[1..], corpus.edge);
    while (sentences.next()) |one| if (sentences.peek() != null) try std.testing.expect(corpus.allows(one));
}
// #endregion test
