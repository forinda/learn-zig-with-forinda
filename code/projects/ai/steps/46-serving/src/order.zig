//! Training a writer on phrases, and then using it as a judge: of two orders, the one it finds likelier wins.

const std = @import("std");
const adjectives = @import("adjectives.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const Gpt = @import("gpt.zig").Gpt;
const Graph = graphs.Graph;
const Id = graphs.Id;
const Phrase = adjectives.Phrase;

pub const options: Gpt.Options = .{ .words = adjectives.vocabulary.len };

// #region learn
/// One step, from 32 phrases in the right order. The ones with a held-out pair of kinds are left out, so the network
/// never sees those two kinds together.
pub fn batch(scratch: *std.heap.ArenaAllocator, net: *Gpt, random: std.Random, done: usize, all: usize) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const own = try sentences.leaves(&graph, net.params);
    var sum = try graph.number(0);
    var words: usize = 0;
    for (0..32) |_| {
        const phrase = adjectives.inOrder(random, 2 + random.uintLessThan(usize, 3));
        if (adjectives.heldOut(phrase)) continue;
        const text, const next = try both(graph.arena, phrase);
        words += next.len;
        // Each phrase counts by its length, so every word weighs the same.
        const cost = try graph.cost(try net.scores(&graph, own, text), next);
        sum = try graph.add(sum, try graph.times(cost, try graph.number(@floatFromInt(next.len))));
    }
    const loss = try graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(words))));
    graph.backward(loss);
    net.optimizer.rate = 0.01 * (1 - @as(f64, @floatFromInt(done)) / @as(f64, @floatFromInt(all)));
    net.optimizer.step(net.params);
    return graph.at(loss).values[0];
}

/// The words a network reads, and the ones it should guess: the edge, then the phrase, and the edge again at the end.
fn both(arena: std.mem.Allocator, phrase: Phrase) !struct { []const u8, []const usize } {
    const text = try arena.alloc(u8, phrase.len + 1);
    const next = try arena.alloc(usize, phrase.len + 1);
    text[0] = adjectives.edge;
    @memcpy(text[1..], phrase.words[0..phrase.len]);
    for (next, 0..) |*answer, i| answer.* = if (i == phrase.len) adjectives.edge else phrase.words[i];
    return .{ text, next };
}
// #endregion learn

// #region judge
/// How surprised the network is by a phrase: the sum of the logs of the chances it gave each word. Nearer to 0 is likelier.
pub fn surprise(net: *const Gpt, graph: *Graph, own: []const Id, phrase: Phrase) !f64 {
    const text, const next = try both(graph.arena, phrase);
    const scores = graph.at(try net.scores(graph, own, text));
    var sum: f64 = 0;
    for (next, 0..) |answer, i| sum += @log(graphs.share(scores.values[i * scores.cols ..][0..scores.cols], answer));
    return sum;
}

/// The judge: of a phrase and the same words in another order, is the right one likelier?
pub fn prefers(net: *const Gpt, graph: *Graph, own: []const Id, right: Phrase, wrong: Phrase) !bool {
    return try surprise(net, graph, own, right) > try surprise(net, graph, own, wrong);
}

/// Of `many` tries, how often the network picks the right order. With `only_held`, both adjectives are of a pair of
/// kinds that never stood together while training.
pub fn judges(net: *const Gpt, arena: std.mem.Allocator, random: std.Random, only_held: bool, adjective_count: usize, many: usize) !f64 {
    var graph: Graph = .{ .arena = arena };
    const own = try sentences.leaves(&graph, net.params);
    var good: f64 = 0;
    var count: f64 = 0;
    for (0..many) |i| {
        const phrase = if (only_held) adjectives.onlyHeld(random, i % adjectives.held.len) else again: {
            const one = adjectives.inOrder(random, adjective_count);
            if (adjectives.heldOut(one)) continue;
            break :again one;
        };
        good += @floatFromInt(@intFromBool(try prefers(net, &graph, own, phrase, adjectives.swapped(random, phrase))));
        count += 1;
    }
    return good / count;
}

/// The same for the counting table, so the two can be set side by side.
pub fn tells(table: adjectives.Table, random: std.Random, only_held: bool, adjective_count: usize, many: usize) f64 {
    var good: f64 = 0;
    var count: f64 = 0;
    for (0..many) |i| {
        const phrase = if (only_held) adjectives.onlyHeld(random, i % adjectives.held.len) else again: {
            const one = adjectives.inOrder(random, adjective_count);
            if (adjectives.heldOut(one)) continue;
            break :again one;
        };
        good += @floatFromInt(@intFromBool(table.says(random, phrase)));
        good += @floatFromInt(@intFromBool(!table.says(random, adjectives.swapped(random, phrase))));
        count += 2;
    }
    return good / count;
}
// #endregion judge

// #region ladder
/// For each pair of kinds: how often the network puts the first before the second, over all 16 pairs of their words.
/// The answer should be 100% below the line and 0% above it, whatever the words are.
pub fn ladder(net: *const Gpt, arena: std.mem.Allocator, out: *[adjectives.kinds][adjectives.kinds]f64) !void {
    var graph: Graph = .{ .arena = arena };
    const own = try sentences.leaves(&graph, net.params);
    for (0..adjectives.kinds) |earlier| for (0..adjectives.kinds) |later| {
        if (earlier == later) {
            out[earlier][later] = 0;
            continue;
        }
        var good: f64 = 0;
        for (0..4) |a| for (0..4) |b| {
            var phrase: Phrase = .{ .len = 4 };
            phrase.words[0] = 1; // "the"
            phrase.words[1] = @intCast(adjectives.first_adjective + 4 * earlier + a);
            phrase.words[2] = @intCast(adjectives.first_adjective + 4 * later + b);
            phrase.words[3] = adjectives.first_noun;
            var other = phrase;
            std.mem.swap(u8, &other.words[1], &other.words[2]);
            good += @floatFromInt(@intFromBool(try prefers(net, &graph, own, phrase, other)));
        };
        out[earlier][later] = good / 16;
    };
}
// #endregion ladder
