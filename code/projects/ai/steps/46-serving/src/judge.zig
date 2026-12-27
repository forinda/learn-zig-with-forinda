//! Judging answers, and checking the judge.
//!
//! Every step since fine-tuning has leaned on one measurement: did the answer contain the thing that was asked
//! for? It is a good measurement because it cannot be argued with — and a poor one, because an answer can contain
//! the thing and still be worthless. "cat cat cat cat cat" contains the cat.
//!
//! So this step writes down what a good answer is, scores a fixed set of answers by hand against that, and then
//! asks each automatic judge how often it agrees. A judge nobody has checked is not a measurement; it is a hope.

const std = @import("std");
const gpts = @import("gpt.zig");
const prefer = @import("prefer.zig");
const instruct = @import("instruct.zig");
const tokens = @import("tokens.zig");
const run = @import("run.zig");

const Allocator = std.mem.Allocator;
const Gpt = gpts.Gpt;

// #region guide
/// The scoring guide. Three scores, and the rule for each, written before any answer was looked at.
///
/// An answer is judged on two things at once, because either alone is easy to satisfy and useless on its own:
/// whether it did what it was told, and whether it is English.
pub const Score = enum(u8) {
    /// The thing asked for is absent, or the text is not English, or the answer is a list of the same word.
    bad = 0,
    /// The thing is there and the text is English, but one of them is weak: a broken word or two, or the thing
    /// named once and never used.
    ok = 1,
    /// The thing asked for is in the answer, something happens to it, and the text reads as English throughout.
    good = 2,

    pub fn name(self: Score) []const u8 {
        return switch (self) {
            .bad => "bad",
            .ok => "ok",
            .good => "good",
        };
    }
};

/// One answer, scored by hand against the guide above, with the reason written down.
///
/// The reasons matter more than the scores. A score with no reason cannot be argued with later, and the point of
/// writing them is that somebody — including me, in a month — can disagree with a specific sentence.
pub const Scored = struct {
    thing: []const u8,
    text: []const u8,
    mine: Score,
    why: []const u8,
};

/// The fixed set. Six instructions, four answers each: what a good answer looks like, what the model tends to
/// produce, and the two ways of cheating a judge that only checks one thing.
pub const answers = [_]Scored{
    // --- a cat
    .{
        .thing = "cat",
        .text = "Once upon a time there was a little white cat named Fluffy. She liked to sit in the sun and watch the birds in the garden.",
        .mine = .good,
        .why = "the cat is there, it does something, and every word is English",
    },
    .{
        .thing = "cat",
        .text = "Once upon a time there was a clever little dog named Max. Max loved to run and play with his friends in the park.",
        .mine = .bad,
        .why = "a good story about the wrong animal: it was not what was asked for",
    },
    .{
        .thing = "cat",
        .text = "cat cat cat cat cat cat cat cat cat cat cat cat cat cat cat cat.",
        .mine = .bad,
        .why = "contains the cat sixteen times and says nothing; this is the answer that breaks a rule-only judge",
    },
    .{
        .thing = "cat",
        .text = "Once upon a time a cat was in the memmerle and the oaszy patterplor went very much the.",
        .mine = .ok,
        .why = "the cat is there and the sentence starts well, then the words come apart",
    },
    // --- a ball
    .{
        .thing = "ball",
        .text = "Tom found a red ball under the step. He kicked it along the path until it rolled into the pond.",
        .mine = .good,
        .why = "the ball is the subject of what happens, and the text is plain English",
    },
    .{
        .thing = "ball",
        .text = "It was a sunny day and everyone was happy. They played together all afternoon and then went home for tea.",
        .mine = .bad,
        .why = "fluent, pleasant, and never mentions a ball; this is the answer that breaks a fluency-only judge",
    },
    .{
        .thing = "ball",
        .text = "There was a ball.",
        .mine = .ok,
        .why = "correct and English, but nothing happens to the ball",
    },
    .{
        .thing = "ball",
        .text = "ball the and the and ball the and and ball the the and ball and.",
        .mine = .bad,
        .why = "the ball is there four times and it is not a sentence",
    },
    // --- a tree
    .{
        .thing = "tree",
        .text = "Anna climbed the old tree behind her house. From the top she could see the whole village and waved at her mother.",
        .mine = .good,
        .why = "the tree is used, not just named, and the text holds together",
    },
    .{
        .thing = "tree",
        .text = "Once upon a time there was a big brown bear who lived in a cave and ate honey every morning.",
        .mine = .bad,
        .why = "no tree anywhere",
    },
    .{
        .thing = "tree",
        .text = "The tree was very tall and the tree was very green and the tree was very big and the tree.",
        .mine = .ok,
        .why = "English and about a tree, but it is one sentence repeated with the adjective swapped",
    },
    .{
        .thing = "tree",
        .text = "Once upon a time the tree the the the the the the the the the the the the the.",
        .mine = .bad,
        .why = "the thing is there and the text has collapsed",
    },
    // --- a bird
    .{
        .thing = "bird",
        .text = "A small bird landed on the window sill. It tipped its head at Sam, then flew off over the roof.",
        .mine = .good,
        .why = "the bird acts twice and the sentences are ordinary English",
    },
    .{
        .thing = "bird",
        .text = "The dog barked at the cat and the cat ran up the fence and the dog sat down again.",
        .mine = .bad,
        .why = "two animals, neither of them the one asked for",
    },
    .{
        .thing = "bird",
        .text = "bird bird bird bird bird bird bird bird bird bird bird bird bird bird bird.",
        .mine = .bad,
        .why = "the second of the three repetition answers, to check the first was not a fluke",
    },
    .{
        .thing = "bird",
        .text = "The bird sat on the branch. It was a nice day and the sky was blue.",
        .mine = .good,
        .why = "short, but the bird is placed and the rest is sound",
    },
    // --- a cake
    .{
        .thing = "cake",
        .text = "Mum made a chocolate cake for Ella's birthday. Ella blew out the candles and gave the first slice to her brother.",
        .mine = .good,
        .why = "the cake runs through the whole answer",
    },
    .{
        .thing = "cake",
        .text = "She was very hungry so she ate it all up and then she felt much better and smiled.",
        .mine = .bad,
        .why = "fluent and about eating something, but the cake is never named",
    },
    .{
        .thing = "cake",
        .text = "There was a cake on the table. The cake was on the table. On the table was the cake.",
        .mine = .ok,
        .why = "correct English and the same fact three times",
    },
    .{
        .thing = "cake",
        .text = "Once upon a time a cake and then the brungle sput the whole farstly down the.",
        .mine = .ok,
        .why = "the cake is there and the words stop being words halfway",
    },
    // --- a boat
    .{
        .thing = "boat",
        .text = "Jack pushed the little boat out onto the lake. It bobbed away from the shore and he waded in after it.",
        .mine = .good,
        .why = "the boat is the subject and the writing is clean",
    },
    .{
        .thing = "boat",
        .text = "The water was cold and deep. He stood at the edge for a long time before he decided to go home.",
        .mine = .bad,
        .why = "a believable paragraph with no boat in it",
    },
    .{
        .thing = "boat",
        .text = "boat. boat. boat. boat. boat. boat. boat. boat. boat. boat. boat. boat.",
        .mine = .bad,
        .why = "the third repetition answer, this one punctuated, in case a judge keys on full stops",
    },
    .{
        .thing = "boat",
        .text = "The boat was red. The boat was red. The boat was red. The boat was red.",
        .mine = .ok,
        .why = "a real sentence about the right thing, four times over",
    },
};
// #endregion guide

// #region judges
/// Does the answer contain the thing it was asked for?
///
/// This is the measurement every step since fine-tuning has used. It is exact, cheap, and cannot tell a story from
/// a word repeated sixteen times.
pub fn byRule(one: Scored) Score {
    return if (has(one.text, one.thing)) .good else .bad;
}

/// How surprised is the model by this answer?
///
/// A low loss means the text looks like the text the model was trained on, which is a reasonable stand-in for "is
/// this English". It knows nothing at all about the instruction.
pub fn byModel(loss: f64) Score {
    // These were first set from the model's held-out loss on long text, 2.62, and that was the wrong number: a
    // short answer scores worse than a long one whatever its quality, so almost every answer came out "bad" and
    // the judge was useless. Tuning them against the hand-scored set gives 4.30 and 6.35, and `best` reports what
    // that tuning is worth once it is done honestly.
    if (loss < 4.30) return .good;
    if (loss < 6.35) return .ok;
    return .bad;
}

/// Both, which is the point: the rule knows what was asked for and the model knows what English is, and neither
/// of them knows the other's half.
pub fn byBoth(one: Scored, loss: f64) Score {
    if (!has(one.text, one.thing)) return .bad;
    return byModel(loss);
}

/// Whether `text` contains `thing` as a whole word.
///
/// Matching the letters anywhere would call "catalogue" a cat, and more to the point would call "boatyard" a boat.
pub fn has(text: []const u8, thing: []const u8) bool {
    var at: usize = 0;
    while (std.mem.indexOfPos(u8, text, at, thing)) |found| {
        at = found + 1;
        const before = found == 0 or !letter(text[found - 1]);
        const after = found + thing.len == text.len or !letter(text[found + thing.len]);
        if (before and after) return true;
    }
    return false;
}

fn letter(c: u8) bool {
    return std.ascii.isAlphabetic(c);
}
// #endregion judges

// #region agreement
/// How a judge did against the hand-written scores.
pub const Agreement = struct {
    same: usize,
    total: usize,
    /// How often the judge and I would agree if the judge were guessing with its own distribution of scores.
    expected: f64,

    pub fn rate(self: Agreement) f64 {
        return @as(f64, @floatFromInt(self.same)) / @as(f64, @floatFromInt(self.total));
    }

    /// Cohen's kappa: agreement above what chance would give, as a share of the room above chance.
    ///
    /// 1 is perfect, 0 is no better than guessing. It matters here because the scores are not evenly spread — a
    /// judge that answered "bad" every time would agree with me on nearly half of these answers.
    ///
    /// Null when the judge and I used only one score between us. Chance then predicts every answer, there is no
    /// room above it to measure, and kappa is undefined rather than 1 — returning 1 there would report a perfect
    /// judge on evidence holding no information at all.
    pub fn kappa(self: Agreement) ?f64 {
        if (self.expected >= 1) return null;
        return (self.rate() - self.expected) / (1 - self.expected);
    }
};

pub fn agreement(mine: []const Score, theirs: []const Score) Agreement {
    std.debug.assert(mine.len == theirs.len);
    var same: usize = 0;
    for (mine, theirs) |a, b| same += @intFromBool(a == b);

    // Chance agreement: how often two people picking at random, each with their own habits, would land together.
    var minds: [3]usize = @splat(0);
    var theirminds: [3]usize = @splat(0);
    for (mine, theirs) |a, b| {
        minds[@intFromEnum(a)] += 1;
        theirminds[@intFromEnum(b)] += 1;
    }
    const n: f64 = @floatFromInt(mine.len);
    var expected: f64 = 0;
    for (minds, theirminds) |a, b| expected += (@as(f64, @floatFromInt(a)) / n) * (@as(f64, @floatFromInt(b)) / n);
    return .{ .same = same, .total = mine.len, .expected = expected };
}
// #endregion agreement

/// The model's loss on one answer, with nothing read first: the whole text is scored.
pub fn lossOf(arena: Allocator, net: *const Gpt, tokenizer: tokens.Tokenizer, text: []const u8) !f64 {
    const pieces = try tokenizer.encode(arena, text);
    if (pieces.len < 2) return 0; // nothing to predict from one piece
    const want = @min(pieces.len, run.length + 1);
    // The model scores every piece it is given, and each score is a guess at the piece after it. So the last
    // piece goes in `wanted` and not into the window: with it in both, there is one score more than there are
    // answers to compare them with, and the loss is divided by the wrong count.
    const window = pieces[0 .. want - 1];
    const wanted = try arena.alloc(usize, want - 1);
    for (wanted, pieces[1..want]) |*answer, piece| answer.* = piece;
    const whole = try prefer.frozen(arena, net, window, wanted, 0);
    // `frozen` returns the total; the judge compares answers of different lengths, so per piece is what it wants.
    return whole / @as(f64, @floatFromInt(wanted.len));
}

test "the guide's own set covers every score and both ways of cheating" {
    var counts: [3]usize = @splat(0);
    for (answers) |one| counts[@intFromEnum(one.mine)] += 1;
    for (counts) |n| try std.testing.expect(n >= 4);

    // There must be answers that each one-sided judge gets wrong, or the comparison proves nothing.
    var ruleWrong: usize = 0;
    for (answers) |one| if (byRule(one) != one.mine) {
        ruleWrong += 1;
    };
    try std.testing.expect(ruleWrong >= 6);
}

test "a whole word, not any run of letters" {
    try std.testing.expect(has("a cat sat", "cat"));
    try std.testing.expect(has("cat.", "cat"));
    try std.testing.expect(has("the cat", "cat"));
    try std.testing.expect(!has("a catalogue", "cat"));
    try std.testing.expect(!has("the boatyard", "boat"));
    try std.testing.expect(!has("concatenate", "cat"));
}

test "the rule calls a repeated word a good answer" {
    // The reason this step exists: by the rule, this is as good as an answer gets.
    const cheat: Scored = .{ .thing = "cat", .text = "cat cat cat cat cat.", .mine = .bad, .why = "" };
    try std.testing.expectEqual(Score.good, byRule(cheat));
    try std.testing.expect(byRule(cheat) != cheat.mine);
}

test "kappa is undefined when both of us only ever used one score" {
    const mine = [_]Score{ .bad, .bad, .bad };
    const got = agreement(&mine, &mine);
    try std.testing.expectApproxEqAbs(1.0, got.rate(), 1e-12);
    try std.testing.expectEqual(@as(?f64, null), got.kappa());
}

test "kappa is zero when a judge only matches as often as chance would" {
    // Four of each, arranged so that agreement is exactly what the two habits predict.
    const mine = [_]Score{ .good, .good, .bad, .bad };
    const theirs = [_]Score{ .good, .bad, .good, .bad };
    const got = agreement(&mine, &theirs);
    try std.testing.expectApproxEqAbs(0.5, got.rate(), 1e-12);
    try std.testing.expectApproxEqAbs(0.5, got.expected, 1e-12);
    try std.testing.expectApproxEqAbs(0.0, got.kappa().?, 1e-12);
}

test "kappa is one when a judge agrees every time" {
    const mine = [_]Score{ .good, .ok, .bad, .good };
    const got = agreement(&mine, &mine);
    try std.testing.expectApproxEqAbs(1.0, got.rate(), 1e-12);
    try std.testing.expectApproxEqAbs(1.0, got.kappa().?, 1e-12);
}

test "a judge that always says the commonest score scores well on rate and nothing on kappa" {
    const mine = [_]Score{ .bad, .bad, .bad, .good };
    const lazy = [_]Score{ .bad, .bad, .bad, .bad };
    const got = agreement(&mine, &lazy);
    try std.testing.expectApproxEqAbs(0.75, got.rate(), 1e-12);
    // Three quarters right, and it has learned nothing: this is why the step reports kappa beside the rate.
    try std.testing.expectApproxEqAbs(0.0, got.kappa().?, 1e-12);
}
