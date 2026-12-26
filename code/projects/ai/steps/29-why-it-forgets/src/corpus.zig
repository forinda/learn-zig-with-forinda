//! The words the network learns from: a small grammar that writes sentences and knows each word's part of speech.

const std = @import("std");

// #region words
pub const Tag = enum { edge, determiner, adjective, noun, verb, auxiliary, preposition };
pub const tag_count = std.enums.values(Tag).len;

/// A word's number is its place here. Word 0 stands for the edge of a sentence, before its first word and after its last.
pub const vocabulary = [_][]const u8{
    ".",
    "the", "every", "that", // determiners
    "fast", "tired", "steep", "young", // adjectives
    "rider", "team", "road", "bunch", // nouns
    "climb", "sprint", "race", "ride", // nouns, and verbs
    "sees", "likes", "wins", // verbs
    "recover", // a verb, after an auxiliary
    "can", "will", // auxiliaries
    "near", "with", // prepositions
};
pub const edge = 0;

/// The number of a word, or null for a word the network has never met.
pub fn find(word: []const u8) ?u8 {
    for (vocabulary, 0..) |known, i| if (std.mem.eql(u8, known, word)) return @intCast(i);
    return null;
}
// #endregion words

// #region grammar
/// A place in a sentence: the words that fit (numbers `from` up to, not including, `to`) and what they are there.
const Slot = struct { from: u8, to: u8, tag: Tag };

const det: Slot = .{ .from = 1, .to = 4, .tag = .determiner };
const adj: Slot = .{ .from = 4, .to = 8, .tag = .adjective };
const noun: Slot = .{ .from = 8, .to = 16, .tag = .noun };
const verb: Slot = .{ .from = 16, .to = 19, .tag = .verb };
const base: Slot = .{ .from = 12, .to = 16, .tag = .verb }; // climb, sprint, race, ride again: verbs here
const aux: Slot = .{ .from = 20, .to = 22, .tag = .auxiliary };
const prep: Slot = .{ .from = 22, .to = 24, .tag = .preposition };
const rest: Slot = .{ .from = 19, .to = 20, .tag = .verb };

const patterns = [_][]const Slot{
    &.{ det, noun, verb, det, noun },
    &.{ det, adj, noun, verb, det, noun },
    &.{ det, noun, verb, det, adj, noun },
    &.{ det, noun, aux, rest },
    &.{ det, adj, noun, aux, base, prep, det, noun },
    &.{ det, noun, aux, base, prep, det, adj, noun },
};
pub const longest = 8;
// #endregion grammar

// #region sentence
pub const Sentence = struct {
    words: [longest]u8 = @splat(edge),
    tags: [longest]Tag = @splat(.edge),
    len: usize = 0,

    pub fn random(r: std.Random) Sentence {
        const pattern = patterns[r.uintLessThan(usize, patterns.len)];
        var s: Sentence = .{ .len = pattern.len };
        for (pattern, s.words[0..pattern.len], s.tags[0..pattern.len]) |slot, *word, *tag| {
            word.* = r.intRangeLessThan(u8, slot.from, slot.to);
            tag.* = slot.tag;
        }
        return s;
    }

    /// The word at `i`, counted from the first; the edge before the start and after the end.
    pub fn at(s: Sentence, i: isize) u8 {
        return if (i < 0 or i >= s.len) edge else s.words[@intCast(i)];
    }

    // #region held-out
    /// One sentence in five is kept away from training, to test on. The same sentence always gives the same answer.
    pub fn heldOut(s: Sentence) bool {
        return std.hash.Crc32.hash(s.words[0..s.len]) % 5 == 0;
    }
    // #endregion held-out
};

/// A random sentence that is (or isn't) held out.
pub fn draw(r: std.Random, held_out: bool) Sentence {
    while (true) {
        const s: Sentence = .random(r);
        if (s.heldOut() == held_out) return s;
    }
}
// #endregion sentence

// #region floor
/// The mean loss of a writer that knows the grammar itself. No writer can do better in the long run: it is how much
/// is left to chance (the entropy).
pub fn floor() f64 {
    var surprise: f64 = 0; // of a whole sentence: which pattern, then which word at each place
    var words: f64 = 0;
    for (patterns) |pattern| {
        surprise += @log(@as(f64, patterns.len));
        for (pattern) |slot| surprise += @log(@as(f64, @floatFromInt(slot.to - slot.from)));
        words += @floatFromInt(pattern.len + 1); // and the edge that ends it
    }
    return surprise / words;
}
// #endregion floor

/// Whether the grammar could have written these words.
pub fn allows(words: []const u8) bool {
    for (patterns) |pattern| {
        if (pattern.len != words.len) continue;
        for (pattern, words) |slot, word| {
            if (word < slot.from or word >= slot.to) break;
        } else return true;
    }
    return false;
}

// #region ambiguous
/// Whether a word is a noun in one sentence and a verb in another.
pub fn ambiguous(word: u8) bool {
    return word >= base.from and word < base.to;
}
// #endregion ambiguous

// #region test
test "the grammar allows what it writes, and nothing else" {
    var prng: std.Random.DefaultPrng = .init(1);
    for (0..1000) |_| {
        const s: Sentence = .random(prng.random());
        try std.testing.expect(allows(s.words[0..s.len]));
    }
    const the = find("the").?;
    const rider = find("rider").?;
    try std.testing.expect(!allows(&.{ the, the, rider }));
    try std.testing.expectEqual(null, find("bicycle"));
}

test "about one sentence in five is held out" {
    var prng: std.Random.DefaultPrng = .init(1);
    var held: usize = 0;
    for (0..10_000) |_| held += @intFromBool(Sentence.random(prng.random()).heldOut());
    try std.testing.expect(held > 1700 and held < 2300);
}
// #endregion test
