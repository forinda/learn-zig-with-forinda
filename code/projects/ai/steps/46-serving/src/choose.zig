//! Choosing the next word from the scores the model gives.
//!
//! Every step so far has picked a word in proportion to its share: a word the model gives 1 chance in 2,000 is picked
//! about once in every 2,000 words. There are 2,048 pieces, and most of them are wrong in any given place, so those
//! crumbs add up: roughly half the chance in a trained model sits in words that do not belong. Pick from all of them
//! and a story goes wrong every few sentences, not because the model is wrong, but because we asked it to be.
//!
//! The three ways below all narrow the field before the roll. None of them changes a single weight.

const std = @import("std");
const graphs = @import("graph.zig");

// #region how
/// How to pick the next word from a row of scores.
pub const How = union(enum) {
    /// Every word, in proportion to its share. What stage 8 has done until now.
    plain,
    /// Scores divided by `heat` before the shares are worked out. Below 1 sharpens the model's opinion, above 1
    /// flattens it. At 0 the highest score always wins.
    heat: f64,
    /// Only the `k` highest-scoring words, their shares worked out again among themselves.
    top: usize,
    /// The fewest words whose shares together reach `mass`, which is a different count in every place: one where the
    /// model is sure, dozens where it is not (Holtzman and others, 2020, who called it nucleus sampling).
    nucleus: f64,
};
// #endregion how

// #region pick
/// The index of the next word. `room` is working space, as long as `scores`; nothing is allocated here.
pub fn pick(scores: []const f64, how: How, random: std.Random, room: []f64) usize {
    // Twice the scores: the chances, and room for `keepMass` to put them in order.
    std.debug.assert(room.len >= 2 * scores.len);
    const chances = room[0..scores.len];

    switch (how) {
        .plain => graphs.shares(scores, chances),
        .heat => |heat| {
            // At 0 there is nothing to divide by, and the sharpest the knob goes is one word: the highest score.
            if (heat <= 0) return highest(scores);
            for (scores, chances) |score, *warmed| warmed.* = score / heat;
            graphs.shares(chances, chances);
        },
        .top => |k| {
            graphs.shares(scores, chances);
            keepTop(chances, k);
        },
        .nucleus => |mass| {
            graphs.shares(scores, chances);
            keepMass(chances, mass, room[scores.len..]);
        },
    }
    return roll(chances, random);
}

/// Which score is the highest. The first of them, if two are equal, so the answer never depends on the roll.
pub fn highest(scores: []const f64) usize {
    var best: usize = 0;
    for (scores, 0..) |score, i| if (score > scores[best]) {
        best = i;
    };
    return best;
}

/// Spins the wheel: a word's slice of the way from 0 to 1 is its chance.
fn roll(chances: []const f64, random: std.Random) usize {
    var left = random.float(f64);
    for (chances, 0..) |chance, i| {
        left -= chance;
        if (left < 0) return i;
    }
    return chances.len - 1; // rounding can leave a crumb at the end
}
// #endregion pick

// #region keep
/// Zeroes every chance but the `k` highest, then shares out what is left so they add to 1 again.
fn keepTop(chances: []f64, k: usize) void {
    if (k == 0 or k >= chances.len) return;
    const cut = nth(chances, k - 1); // the kth highest chance; anything below it goes
    // Everything above the cut is kept outright; the ties at the cut fill whatever room is left. Counting from the
    // front instead would let words equal to the cut use up the places and drop a higher word further along.
    var above: usize = 0;
    for (chances) |chance| {
        if (chance > cut) above += 1;
    }
    var ties = k - above;
    var kept: f64 = 0;
    for (chances) |*chance| {
        if (chance.* > cut) {
            kept += chance.*;
        } else if (chance.* == cut and ties > 0) {
            ties -= 1;
            kept += chance.*;
        } else chance.* = 0;
    }
    for (chances) |*chance| chance.* /= kept;
}

/// Zeroes every chance outside the smallest group reaching `mass`, then shares out what is left.
fn keepMass(chances: []f64, mass: f64, scratch: []f64) void {
    if (mass >= 1) return;
    // Walk down from the highest, adding up, until the total reaches `mass`. The chance that took it over is kept:
    // the group is the *smallest* that reaches it, so it has to include the one that got there.
    //
    // This used to call `nth` once for each piece it kept, which reads the whole row each time. Step 40 measured it:
    // at a place where the model was unsure, top-p kept 185 pieces and that cost about 35 million comparisons for
    // one word. Putting the row in order once costs about 22 thousand, and the pieces come out in the order this
    // walk wants them anyway.
    const sorted = scratch[0..chances.len];
    @memcpy(sorted, chances);
    std.mem.sort(f64, sorted, {}, std.sort.desc(f64));
    var cut: f64 = sorted[0];
    var sum: f64 = 0;
    var want: usize = 0; // how many the walk took: the smallest group that reaches `mass`
    for (sorted) |one| {
        cut = one;
        sum += one;
        want += 1;
        if (sum >= mass) break;
    }
    // As in `keepTop`: `>= cut` alone would keep every word tied at the cut, which can be far more than the walk
    // took, and the group would no longer be the smallest one reaching the mass.
    var above: usize = 0;
    for (chances) |chance| {
        if (chance > cut) above += 1;
    }
    var ties = want - above;
    var kept: f64 = 0;
    for (chances) |*chance| {
        if (chance.* > cut) {
            kept += chance.*;
        } else if (chance.* == cut and ties > 0) {
            ties -= 1;
            kept += chance.*;
        } else chance.* = 0;
    }
    for (chances) |*chance| chance.* /= kept;
}

/// The `n`th largest value (0 is the largest), without sorting the row: 2,048 chances are picked over once per word,
/// and a sort of all of them for a top-k of 40 is work thrown away.
fn nth(values: []const f64, n: usize) f64 {
    var cut = std.math.inf(f64);
    var passed: usize = 0; // how many values are already above `cut`
    while (true) {
        // The next value down, and how many share it: equal values are equally the nth largest, and stepping over
        // them one rank at a time would walk past the one actually being asked for.
        var best = -std.math.inf(f64);
        var same: usize = 0;
        for (values) |value| {
            if (value >= cut) continue;
            if (value > best) {
                best = value;
                same = 1;
            } else if (value == best) same += 1;
        }
        if (same == 0) return cut; // nothing smaller left
        if (passed + same > n) return best;
        passed += same;
        cut = best;
    }
}
// #endregion keep

// #region test
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectApproxEqAbs = std.testing.expectApproxEqAbs;

test "tied chances do not push a higher word out" {
    // Scores [0, 1, 1, 2] with top-3: the two middle words tie. Counting from the front used to fill all three
    // places before reaching the highest word, which then got no chance at all.
    var chances = [_]f64{ 0.072, 0.197, 0.197, 0.535 };
    keepTop(&chances, 3);
    try std.testing.expect(chances[3] > 0); // the highest word, kept
    try std.testing.expectEqual(0, chances[0]); // the lowest, dropped
    var sum: f64 = 0;
    for (chances) |chance| sum += chance;
    try std.testing.expectApproxEqRel(1, sum, 1e-12);

    // The nth largest counts duplicates: with [0.5, 0.5, 0.9] the second largest is 0.5, not something below it.
    try std.testing.expectEqual(0.5, nth(&[_]f64{ 0.5, 0.5, 0.9 }, 1));
    try std.testing.expectEqual(0.9, nth(&[_]f64{ 0.5, 0.5, 0.9 }, 0));
}

test "a tied nucleus keeps the smallest group, not everything equal to the cut" {
    // Four words of equal chance with half the mass wanted: two reach it, so two is the answer. Keeping every
    // word equal to the cut would keep all four and leave the choice no narrower than before.
    var chances = [_]f64{ 0.25, 0.25, 0.25, 0.25 };
    var scratch: [4]f64 = undefined;
    keepMass(&chances, 0.5, &scratch);
    var kept: usize = 0;
    for (chances) |chance| {
        if (chance > 0) kept += 1;
    }
    try std.testing.expectEqual(2, kept);
}

test "plain picking matches the shares it was given" {
    var prng: std.Random.DefaultPrng = .init(7);
    const scores = [_]f64{ 2, 1, 0 };
    var room: [12]f64 = undefined; // twice the scores: pick puts them in order in the second half
    var counts: [3]f64 = @splat(0);
    const rounds = 200_000;
    for (0..rounds) |_| counts[pick(&scores, .plain, prng.random(), &room)] += 1;

    var want: [3]f64 = undefined;
    graphs.shares(&scores, &want);
    for (counts, want) |count, chance| try expectApproxEqAbs(chance, count / rounds, 0.005);
}

test "heat near 0 always gives the highest score, whatever the roll" {
    var prng: std.Random.DefaultPrng = .init(8);
    const scores = [_]f64{ 0.5, 3, 2.9, -1 };
    var room: [8]f64 = undefined;
    for (0..1000) |_| try expectEqual(@as(usize, 1), pick(&scores, .{ .heat = 0.01 }, prng.random(), &room));
    // And 0 itself, which cannot be divided by, takes the same path.
    for (0..100) |_| try expectEqual(@as(usize, 1), pick(&scores, .{ .heat = 0 }, prng.random(), &room));
}

test "heat of 1 is plain picking" {
    const scores = [_]f64{ 1.5, -0.5, 2, 0 };
    var plain: [4]f64 = undefined;
    var warm: [4]f64 = undefined;
    graphs.shares(&scores, &plain);
    for (scores, &warm) |score, *one| one.* = score / 1;
    graphs.shares(&warm, &warm);
    for (plain, warm) |a, b| try expectApproxEqAbs(a, b, 1e-12);
}

test "high heat flattens: every word moves towards the same chance" {
    const scores = [_]f64{ 4, 1, 0, -2 };
    var cold: [4]f64 = undefined;
    var hot: [4]f64 = undefined;
    for (scores, &cold) |score, *one| one.* = score / 0.5;
    for (scores, &hot) |score, *one| one.* = score / 20;
    graphs.shares(&cold, &cold);
    graphs.shares(&hot, &hot);
    // The gap between the best and the worst word shrinks as the heat rises.
    try expect(hot[0] - hot[3] < cold[0] - cold[3]);
    for (hot) |chance| try expectApproxEqAbs(0.25, chance, 0.06);
}

test "top-k keeps k words and nothing else" {
    var prng: std.Random.DefaultPrng = .init(9);
    const scores = [_]f64{ 3, 2.5, 2, 1, 0, -5 };
    var room: [12]f64 = undefined;
    var seen: [6]bool = @splat(false);
    for (0..20_000) |_| seen[pick(&scores, .{ .top = 3 }, prng.random(), &room)] = true;
    try expectEqual([_]bool{ true, true, true, false, false, false }, seen);
}

test "top-k leaves the kept words in their old proportions" {
    const scores = [_]f64{ 3, 2, 1, -4 };
    var all: [4]f64 = undefined;
    var cut: [4]f64 = undefined;
    graphs.shares(&scores, &all);
    graphs.shares(&scores, &cut);
    keepTop(&cut, 2);
    try expectApproxEqAbs(all[0] / all[1], cut[0] / cut[1], 1e-12);
    try expectApproxEqAbs(1, cut[0] + cut[1], 1e-12);
    try expectEqual(@as(f64, 0), cut[2]);
}

test "top-p takes more words where the model is unsure" {
    var sure: [4]f64 = undefined;
    var unsure: [4]f64 = undefined;
    graphs.shares(&[_]f64{ 8, 0, 0, 0 }, &sure); // one word holds nearly everything
    graphs.shares(&[_]f64{ 0.1, 0, -0.1, -0.2 }, &unsure); // four words, much alike
    var scratch: [4]f64 = undefined;
    keepMass(&sure, 0.9, &scratch);
    keepMass(&unsure, 0.9, &scratch);
    var sure_kept: usize = 0;
    var unsure_kept: usize = 0;
    for (sure) |c| sure_kept += @intFromBool(c > 0);
    for (unsure) |c| unsure_kept += @intFromBool(c > 0);
    try expectEqual(@as(usize, 1), sure_kept);
    try expectEqual(@as(usize, 4), unsure_kept);
}

test "sorting once keeps the same group as walking down one at a time" {
    // The slow walk step 39 shipped, kept here only to check the fast one against it.
    var slow: [64]f64 = undefined;
    var fast: [64]f64 = undefined;
    var scratch: [64]f64 = undefined;
    var prng: std.Random.DefaultPrng = .init(11);
    for (0..40) |_| {
        var scores: [64]f64 = undefined;
        for (&scores) |*score| score.* = prng.random().floatNorm(f64) * 3;
        graphs.shares(&scores, &slow);
        graphs.shares(&scores, &fast);
        for ([_]f64{ 0.3, 0.5, 0.9, 0.99 }) |mass| {
            var one = slow;
            var two = fast;
            slowMass(&one, mass);
            keepMass(&two, mass, &scratch);
            for (one, two) |a, b| try expectApproxEqAbs(a, b, 1e-12);
        }
    }
}

/// `keepMass` as step 39 wrote it, for the test above and nothing else.
fn slowMass(chances: []f64, mass: f64) void {
    if (mass >= 1) return;
    var cut: f64 = 1;
    var sum: f64 = 0;
    var seen: usize = 0;
    while (seen < chances.len) : (seen += 1) {
        cut = nth(chances, seen);
        sum += cut;
        if (sum >= mass) break;
    }
    var kept: f64 = 0;
    for (chances) |*chance| {
        if (chance.* >= cut) kept += chance.* else chance.* = 0;
    }
    for (chances) |*chance| chance.* /= kept;
}

test "top-p keeps the smallest group that reaches the mass" {
    // Shares of about 0.644, 0.237, 0.087, 0.032: the first two reach 0.88, so 0.8 needs exactly those two.
    var chances: [4]f64 = undefined;
    graphs.shares(&[_]f64{ 3, 2, 1, 0 }, &chances);
    var scratch: [4]f64 = undefined;
    keepMass(&chances, 0.8, &scratch);
    try expect(chances[0] > 0 and chances[1] > 0);
    try expectEqual(@as(f64, 0), chances[2]);
    try expectApproxEqAbs(1, chances[0] + chances[1], 1e-12);
}

test "every way still adds up to one" {
    var prng: std.Random.DefaultPrng = .init(10);
    var scores: [64]f64 = undefined;
    for (&scores) |*score| score.* = 6 * (prng.random().float(f64) - 0.5);
    var room: [128]f64 = undefined;
    for ([_]How{ .plain, .{ .heat = 0.7 }, .{ .heat = 1.8 }, .{ .top = 8 }, .{ .nucleus = 0.9 } }) |how| {
        _ = pick(&scores, how, prng.random(), &room);
        var sum: f64 = 0;
        // The chances are the first half; the rest is room for putting them in order.
        for (room[0..scores.len]) |chance| sum += chance;
        try expectApproxEqAbs(1, sum, 1e-12);
    }
}

test "nth finds the order statistics without sorting" {
    const values = [_]f64{ 5, 1, 4, 1, 3 };
    try expectEqual(@as(f64, 5), nth(&values, 0));
    try expectEqual(@as(f64, 4), nth(&values, 1));
    try expectEqual(@as(f64, 3), nth(&values, 2));
}
// #endregion test
