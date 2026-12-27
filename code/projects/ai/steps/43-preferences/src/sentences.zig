//! Trains and judges any network that guesses the next word of a sentence. It needs `params`, an `optimizer`, and
//! `scores(graph, own, text)` with a row for each word.

const std = @import("std");
const corpus = @import("corpus.zig");
const graphs = @import("graph.zig");
const recall = @import("recall.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

/// All weights go into the graph once, however many sentences use them.
pub fn leaves(graph: *Graph, params: []const Grid) ![]Id {
    const own = try graph.arena.alloc(Id, params.len);
    for (own, params) |*id, param| id.* = try graph.leaf(param);
    return own;
}

pub fn weights(params: []const Grid) usize {
    var sum: usize = 0;
    for (params) |param| sum += param.values.len;
    return sum;
}

// #region batch
/// The loss for one sentence: each word is a guess, and so is the end.
fn cost(net: anytype, graph: *Graph, own: []const Id, sentence: corpus.Sentence) !Id {
    const text = try graph.arena.alloc(u8, sentence.len + 1);
    const next = try graph.arena.alloc(usize, sentence.len + 1);
    for (text, next, 0..) |*word, *answer, i| {
        word.* = sentence.at(@as(isize, @intCast(i)) - 1); // before the first word is the edge
        answer.* = sentence.at(@intCast(i));
    }
    return graph.cost(try net.scores(graph, own, text), next);
}

/// One step, from 32 new sentences. The steps get smaller towards the end.
pub fn batch(scratch: *std.heap.ArenaAllocator, net: anytype, random: std.Random, rate: f64, done: usize, all: usize) !f64 {
    var list: [32]corpus.Sentence = undefined;
    for (&list) |*sentence| sentence.* = corpus.draw(random, false);
    return study(scratch, net, &list, rate * (1 - @as(f64, @floatFromInt(done)) / @as(f64, @floatFromInt(all))));
}

/// One step, from exactly these sentences. Returns the loss before it.
pub fn study(scratch: *std.heap.ArenaAllocator, net: anytype, list: []const corpus.Sentence, rate: f64) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const own = try leaves(&graph, net.params);
    var sum = try graph.number(0);
    for (list) |sentence| sum = try graph.add(sum, try cost(net, &graph, own, sentence));
    const loss = try graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(list.len))));
    graph.backward(loss);
    _ = recall.clip(net.params, 1);
    net.optimizer.rate = rate;
    net.optimizer.step(net.params);
    return graph.at(loss).values[0];
}
// #endregion batch

// #region judge
/// The average loss for each word of `many` sentences.
pub fn judge(scratch: *std.heap.ArenaAllocator, net: anytype, random: std.Random, held_out: bool, many: usize) !f64 {
    var sum: f64 = 0;
    var words: f64 = 0;
    for (0..many) |_| {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const sentence = corpus.draw(random, held_out);
        const count: f64 = @floatFromInt(sentence.len + 1);
        sum += count * graph.at(try cost(net, &graph, try leaves(&graph, net.params), sentence)).values[0];
        words += count;
    }
    return sum / words;
}

/// One new sentence, word by word. It ends with the edge, or when it's longer than any that the grammar has.
pub fn write(scratch: *std.heap.ArenaAllocator, net: anytype, random: std.Random, buffer: *[corpus.longest + 2]u8) ![]const u8 {
    buffer[0] = corpus.edge;
    for (1..buffer.len) |len| {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const all = graph.at(try net.scores(&graph, try leaves(&graph, net.params), buffer[0..len]));
        const scores = all.values[(len - 1) * all.cols ..];
        var left = random.float(f64);
        var word: u8 = @intCast(scores.len - 1); // rounding can leave a crumb
        for (0..scores.len) |i| {
            left -= graphs.share(scores, i);
            if (left < 0) {
                word = @intCast(i);
                break;
            }
        }
        if (word == corpus.edge) return buffer[1..len];
        buffer[len] = word;
    }
    return buffer[1..];
}

/// How many of `many` new sentences the grammar allows.
pub fn allowed(scratch: *std.heap.ArenaAllocator, net: anytype, random: std.Random, many: usize) !usize {
    var buffer: [corpus.longest + 2]u8 = undefined;
    var count: usize = 0;
    for (0..many) |_| count += @intFromBool(corpus.allows(try write(scratch, net, random, &buffer)));
    return count;
}
// #endregion judge

// #region slopes
/// For tests: compares the slopes with measured ones, for up to 40 weights of each grid.
pub fn expectSlopes(arena: std.mem.Allocator, net: anytype, text: []const u8, random: std.Random) !void {
    const answers = try arena.alloc(usize, text.len);
    for (answers) |*answer| answer.* = random.uintLessThan(usize, corpus.vocabulary.len);
    const loss = struct {
        fn of(graph: *Graph, n: @TypeOf(net), words: []const u8, next: []const usize) !Id {
            return graph.cost(try n.scores(graph, try leaves(graph, n.params), words), next);
        }
    }.of;
    var graph: Graph = .{ .arena = arena };
    graph.backward(try loss(&graph, net, text, answers));
    var scratch: std.heap.ArenaAllocator = .init(arena);
    for (net.params) |param| for (0..@min(40, param.values.len)) |_| {
        const i = random.uintLessThan(usize, param.values.len);
        const was = param.values[i];
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ 1e-5, -1e-5 }) |*side, move| {
            defer _ = scratch.reset(.retain_capacity);
            param.values[i] = was + move;
            var again: Graph = .{ .arena = scratch.allocator() };
            side.* = again.at(try loss(&again, net, text, answers)).values[0];
        }
        param.values[i] = was;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / 2e-5, param.slopes[i], 1e-7);
    };
}
// #endregion slopes
