//! Tags each word of a sentence with its part of speech, from the word and its two neighbours.

const std = @import("std");
const corpus = @import("corpus.zig");
const matrix = @import("matrix.zig");
const Model = @import("model.zig").Model;
const Score = @import("baseline.zig").Score;

// #region window
/// The word at `i` with the one before and the one after.
fn window(s: corpus.Sentence, i: usize) [3]u8 {
    const at: isize = @intCast(i);
    return .{ s.at(at - 1), s.at(at), s.at(at + 1) };
}
// #endregion window

pub fn init(arena: std.mem.Allocator, random: std.Random) !Model {
    return .init(arena, random, 3, corpus.tag_count);
}

// #region train
/// Learns from `n` training sentences, a word at a time. Returns the mean loss.
pub fn train(model: Model, random: std.Random, n: usize) f64 {
    var total: f64 = 0;
    var words: f64 = 0;
    for (0..n) |_| {
        const s = corpus.draw(random, false);
        for (0..s.len) |i| {
            total += model.learn(&window(s, i), @backingInt(s.tags[i]), 0.05);
            words += 1;
        }
    }
    return total / words;
}
// #endregion train

pub fn guess(model: Model, s: corpus.Sentence, i: usize) corpus.Tag {
    return @fromBackingInt(@intCast(matrix.argMax(model.forward(&window(s, i)))));
}

/// The tagger on `n` held-out sentences.
pub fn score(model: Model, random: std.Random, n: usize) Score {
    var result: Score = .{};
    for (0..n) |_| {
        const s = corpus.draw(random, true);
        for (0..s.len) |i| result.add(s.words[i], guess(model, s, i) == s.tags[i]);
    }
    return result;
}

// #region read
pub const ReadError = error{ UnknownWord, TooLong };

/// A sentence typed by someone, its words looked up. Its tags are what the tagger is asked for.
pub fn read(text: []const u8) ReadError!corpus.Sentence {
    var s: corpus.Sentence = .{};
    var words = std.mem.tokenizeScalar(u8, text, ' ');
    while (words.next()) |word| : (s.len += 1) {
        if (s.len == corpus.longest) return error.TooLong;
        s.words[s.len] = corpus.find(word) orelse return error.UnknownWord;
    }
    return s;
}
// #endregion read

// #region test
test "the neighbours decide whether climb is a noun or a verb" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const model = try init(arena.allocator(), prng.random());
    _ = train(model, prng.random(), 2000);
    const s = score(model, prng.random(), 500);
    try std.testing.expect(Score.percent(s.ambiguous_right, s.ambiguous_total) > 99);
    try std.testing.expectEqual(.verb, guess(model, try read("the rider can climb with that team"), 3));
    try std.testing.expectEqual(.noun, guess(model, try read("the rider likes the climb"), 4));
    try std.testing.expectError(error.UnknownWord, read("the bicycle"));
}
// #endregion test
