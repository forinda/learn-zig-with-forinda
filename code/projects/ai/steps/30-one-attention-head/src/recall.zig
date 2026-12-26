//! How far back can a network remember? It sees a word, then others that say nothing, and at the end it's asked for the first one.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const memories = @import("memory.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region single
/// The slope after `steps` steps back through a memory of a single number: multiplied by the same weight each time.
pub fn single(weight: f64, steps: usize) f64 {
    var slope: f64 = 1;
    for (0..steps) |_| slope *= weight;
    return slope;
}
// #endregion single

// #region clip
/// If all slopes together are longer than `limit`, it makes them shorter, all by the same factor. Returns how long they were.
pub fn clip(params: []const Grid, limit: f64) f64 {
    var sum: f64 = 0;
    for (params) |param| for (param.slopes) |slope| {
        sum += slope * slope;
    };
    const length = @sqrt(sum);
    if (length > limit) for (params) |param| for (param.slopes) |*slope| {
        slope.* *= limit / length;
    };
    return length;
}
// #endregion clip

// #region task
/// One of these is the first word, and has to be remembered.
pub const answers = 4;
/// Then come words that say nothing, 4 to 7, and at the end the question.
pub const question = 2 * answers;

pub fn fill(random: std.Random, text: []u8) void {
    text[0] = random.uintLessThan(u8, answers);
    for (text[1 .. text.len - 1]) |*word| word.* = answers + random.uintLessThan(u8, answers);
    text[text.len - 1] = question;
}
// #endregion task

// #region recall
pub const Options = struct {
    distance: usize,
    kind: @FieldType(Optimizer, "kind") = .adam,
    rate: f64 = 0.01,
    /// The memory's own weights are this many times as large at the start.
    gain: f64 = 1,
    limit: f64 = 1,
};

pub const Recall = struct {
    net: memories.Recurrent,
    optimizer: Optimizer,
    texts: [16][]u8,
    limit: f64,
    /// How many batches in a row had a loss below 0.1.
    streak: usize = 0,

    pub fn init(arena: Allocator, random: std.Random, options: Options) !Recall {
        const net: memories.Recurrent = try .init(arena, random, question + 1, 16);
        for (net.params[1].values) |*w| w.* *= options.gain;
        var texts: [16][]u8 = undefined;
        for (&texts) |*text| text.* = try arena.alloc(u8, options.distance + 1);
        return .{ .net = net, .optimizer = try .init(arena, options.kind, options.rate, net.params), .texts = texts, .limit = options.limit };
    }

    /// Reads 16 texts, and learns only from the guess at the end.
    pub fn batch(recall: *Recall, scratch: *std.heap.ArenaAllocator, random: std.Random) !f64 {
        defer _ = scratch.reset(.retain_capacity);
        for (recall.texts) |text| fill(random, text);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const own = try recall.net.leaves(&graph);
        var memory = try recall.net.empty(&graph, recall.texts.len);
        for (0..recall.texts[0].len) |t| {
            var words: [16]u8 = undefined;
            for (&words, recall.texts) |*word, text| word.* = text[t];
            memory = try recall.net.read(&graph, own, memory, &words);
        }
        var firsts: [16]usize = undefined;
        for (&firsts, recall.texts) |*first, text| first.* = text[0];
        const cost = try graph.cost(try recall.net.scores(&graph, own, memory), &firsts);
        graph.backward(cost);
        _ = clip(recall.net.params, recall.limit);
        recall.optimizer.step(recall.net.params);
        const loss = graph.at(cost).values[0];
        recall.streak = if (loss < 0.1) recall.streak + 1 else 0;
        return loss;
    }

    /// Learns until it knows the answer 20 batches in a row, or gives up. Returns how many batches it took.
    pub fn learn(recall: *Recall, scratch: *std.heap.ArenaAllocator, random: std.Random, most: usize) !?usize {
        for (0..most) |done| {
            _ = try recall.batch(scratch, random);
            if (recall.streak == 20) return done + 1;
        }
        return null;
    }

    /// How many of a thousand new texts it gets right. Guessing gets 250.
    pub fn right(recall: *Recall, arena: Allocator, random: std.Random) !usize {
        var reader: memories.Reader = try .init(arena, recall.net);
        const text = recall.texts[0];
        var count: usize = 0;
        for (0..1000) |_| {
            fill(random, text);
            @memset(reader.memory, 0);
            var chances: [question + 1]f64 = undefined;
            for (text) |word| reader.read(word, &chances);
            count += @intFromBool(std.mem.findMax(f64, &chances) == text[0]);
        }
        return count;
    }
};
// #endregion recall

// #region cliff
/// A memory of a single number that starts at 1 and is multiplied by `w` twelve times. It should be 1 at the end.
pub fn cliff(w: f64) struct { loss: f64, slope: f64 } {
    const off = single(w, 12) - 1;
    return .{ .loss = off * off, .slope = 2 * off * 12 * single(w, 11) };
}

/// One step downhill. The slope is never longer than `limit`.
pub fn walk(w: f64, limit: f64) f64 {
    return w - 0.005 * std.math.clamp(cliff(w).slope, -limit, limit);
}
// #endregion cliff

// #region test
test "a slope fades below 1 and explodes above it" {
    try std.testing.expectApproxEqAbs(0.1216, single(0.9, 20), 1e-4);
    try std.testing.expectApproxEqAbs(6.7275, single(1.1, 20), 1e-4);
    try std.testing.expect(single(0.9, 100) < 3e-5);
    try std.testing.expect(single(1.1, 100) > 13_000);
}

test "clipping shortens all slopes together and keeps their direction" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const params = [_]Grid{ try .init(arena.allocator(), 1, 1), try .init(arena.allocator(), 1, 1) };
    params[0].slopes[0] = 3;
    params[1].slopes[0] = -4;
    try std.testing.expectEqual(5, clip(&params, 10)); // short enough, so nothing happens
    try std.testing.expectEqual(3, params[0].slopes[0]);
    try std.testing.expectEqual(5, clip(&params, 1));
    try std.testing.expectApproxEqAbs(0.6, params[0].slopes[0], 1e-12);
    try std.testing.expectApproxEqAbs(-0.8, params[1].slopes[0], 1e-12);
}

test "the first word is one of the answers, and the last one asks" {
    var prng: std.Random.DefaultPrng = .init(29);
    var text: [8]u8 = undefined;
    for (0..100) |_| {
        fill(prng.random(), &text);
        try std.testing.expect(text[0] < answers);
        for (text[1..7]) |word| try std.testing.expect(word >= answers and word < question);
        try std.testing.expectEqual(question, text[7]);
    }
}

test "it learns to recall a word from three steps ago" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(29);
    var recall: Recall = try .init(arena.allocator(), prng.random(), .{ .distance = 3 });
    try std.testing.expect(try recall.learn(&scratch, prng.random(), 300) != null);
    try std.testing.expect(try recall.right(arena.allocator(), prng.random()) > 950);
}

test "the slope at the cliff agrees with the measured one" {
    for ([_]f64{ 0.7, 1, 1.2 }) |w| {
        const measured = (cliff(w + 1e-6).loss - cliff(w - 1e-6).loss) / 2e-6;
        try std.testing.expectApproxEqAbs(measured, cliff(w).slope, 1e-3);
    }
}

test "without a limit it jumps off the cliff, with one it arrives" {
    try std.testing.expect(walk(1.25, std.math.inf(f64)) < -10);
    var w: f64 = 1.25;
    for (0..60) |_| w = walk(w, 5);
    try std.testing.expectApproxEqAbs(1, w, 1e-3);
}
// #endregion test
