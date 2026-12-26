//! The simplest tagger there is: give each word the part of speech it had most often. Anything cleverer has to beat it.

const std = @import("std");
const corpus = @import("corpus.zig");
const matrix = @import("matrix.zig");
const Matrix = matrix.Matrix;

// #region baseline
/// How often each word (row) was each part of speech (column) in `n` training sentences.
pub fn count(arena: std.mem.Allocator, random: std.Random, n: usize) !Matrix {
    const counts: Matrix = try .init(arena, corpus.vocabulary.len, corpus.tag_count);
    for (0..n) |_| {
        const s = corpus.draw(random, false);
        for (s.words[0..s.len], s.tags[0..s.len]) |word, tag| counts.row(word)[@backingInt(tag)] += 1;
    }
    return counts;
}

pub fn guess(counts: Matrix, word: u8) corpus.Tag {
    return @fromBackingInt(@intCast(matrix.argMax(counts.row(word))));
}
// #endregion baseline

// #region score
/// How many words were tagged right, of all of them and of the ones that can be a noun or a verb.
pub const Score = struct {
    right: usize = 0,
    total: usize = 0,
    ambiguous_right: usize = 0,
    ambiguous_total: usize = 0,

    pub fn add(s: *Score, word: u8, right: bool) void {
        s.right += @intFromBool(right);
        s.total += 1;
        if (!corpus.ambiguous(word)) return;
        s.ambiguous_right += @intFromBool(right);
        s.ambiguous_total += 1;
    }

    pub fn percent(right: usize, total: usize) f64 {
        return 100 * @as(f64, @floatFromInt(right)) / @as(f64, @floatFromInt(total));
    }
};

/// The baseline on `n` held-out sentences.
pub fn score(counts: Matrix, random: std.Random, n: usize) Score {
    var s: Score = .{};
    for (0..n) |_| {
        const sentence = corpus.draw(random, true);
        for (sentence.words[0..sentence.len], sentence.tags[0..sentence.len]) |word, tag| {
            s.add(word, guess(counts, word) == tag);
        }
    }
    return s;
}
// #endregion score

test "the baseline knows every word with one part of speech, and misses some of the rest" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const counts = try count(arena.allocator(), prng.random(), 2000);
    try std.testing.expectEqual(.determiner, guess(counts, corpus.find("the").?));
    const s = score(counts, prng.random(), 1000);
    try std.testing.expectEqual(s.total - s.ambiguous_total, s.right - s.ambiguous_right);
    try std.testing.expect(s.ambiguous_right < s.ambiguous_total);
}
