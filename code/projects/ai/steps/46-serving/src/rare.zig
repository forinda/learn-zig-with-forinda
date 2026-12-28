//! When one answer is rare: which mistakes a model makes, and where to draw the line.

const std = @import("std");
const sample = @import("sample.zig");
const sigmoid = @import("logistic.zig").sigmoid;

// #region counts
/// How often each of the four things happened.
pub const Counts = struct {
    /// It said yes, and it was a yes.
    caught: usize = 0,
    /// It said yes, but it was a no.
    alarms: usize = 0,
    /// It said no, but it was a yes.
    missed: usize = 0,
    /// It said no, and it was a no.
    quiet: usize = 0,

    pub fn of(scores: []const f64, answers: []const bool, line: f64) Counts {
        var counts: Counts = .{};
        for (scores, answers) |score, yes| {
            if (score > line) {
                if (yes) counts.caught += 1 else counts.alarms += 1;
            } else {
                if (yes) counts.missed += 1 else counts.quiet += 1;
            }
        }
        return counts;
    }

    /// The share of right answers.
    pub fn accuracy(counts: Counts) f64 {
        return share(counts.caught + counts.quiet, counts.alarms + counts.missed);
    }

    /// Of those it said yes to: how many were a yes?
    pub fn precision(counts: Counts) f64 {
        return share(counts.caught, counts.alarms);
    }

    /// Of those that were a yes: how many did it find?
    pub fn recall(counts: Counts) f64 {
        return share(counts.caught, counts.missed);
    }

    /// Both in one number. It's close to the smaller one of the two.
    pub fn f1(counts: Counts) f64 {
        return share(2 * counts.caught, counts.alarms + counts.missed);
    }

    /// `part` out of `part` and `rest`. Out of nothing at all, it's 0.
    fn share(part: usize, rest: usize) f64 {
        if (part + rest == 0) return 0;
        return @as(f64, @floatFromInt(part)) / @as(f64, @floatFromInt(part + rest));
    }
};
// #endregion counts

// #region area
/// The chance that a yes, drawn at random, gets a higher score than a no. It's the area under the ROC curve. 0.5 is a coin.
pub fn area(scores: []const f64, answers: []const bool) f64 {
    var wins: f64 = 0;
    var pairs: f64 = 0;
    for (scores, answers) |a, yes| {
        if (!yes) continue;
        for (scores, answers) |b, other| {
            if (other) continue;
            pairs += 1;
            wins += if (a > b) 1 else if (a == b) 0.5 else 0;
        }
    }
    return wins / pairs;
}
// #endregion area

// #region cheapest
/// The line that costs least, if a missed yes costs `miss` and a false alarm costs `alarm`.
pub fn cheapest(scores: []const f64, answers: []const bool, miss: f64, alarm: f64) struct { line: f64, cost: f64 } {
    var line: f64 = 0;
    var cost = std.math.inf(f64);
    // From just below 0 to 1, not 0 to 0.99: `Counts.of` keeps a score only when it is above the line, so the
    // old range left out both flat answers. Calling nothing fraud needs a line of 1, and calling everything fraud
    // needs one below every score. On some sets one of those two is the cheapest answer there is, and the line
    // that came back cost more than doing nothing.
    for (0..102) |i| {
        const at = (@as(f64, @floatFromInt(i)) - 1) / 100;
        const counts: Counts = .of(scores, answers, at);
        const now = miss * @as(f64, @floatFromInt(counts.missed)) + alarm * @as(f64, @floatFromInt(counts.alarms));
        if (now < cost) {
            line = at;
            cost = now;
        }
    }
    return .{ .line = line, .cost = cost };
}
// #endregion cheapest

// #region payments
/// Made-up payments, `rare` of them fraud. What a model has seen in each is a number around 0, or around 3 if it's fraud. The score is
/// the probability that follows from it, with Bayes' rule.
pub fn payments(random: std.Random, rare: f64, scores: []f64, answers: []bool) void {
    for (scores, answers) |*score, *yes| {
        yes.* = sample.uniform(random) < rare;
        const seen = @as(f64, if (yes.*) 3 else 0) + sample.normal(random);
        score.* = sigmoid(3 * seen - 4.5 + @log(rare / (1 - rare)));
    }
}
// #endregion payments

// #region test
test "ten answers counted by hand" {
    const scores = [_]f64{ 0.9, 0.8, 0.7, 0.4, 0.3, 0.2, 0.2, 0.1, 0.1, 0.0 };
    const answers = [_]bool{ true, true, false, true, false, false, false, false, false, false };
    const counts: Counts = .of(&scores, &answers, 0.5);
    try std.testing.expectEqual(Counts{ .caught = 2, .alarms = 1, .missed = 1, .quiet = 6 }, counts);
    try std.testing.expectApproxEqAbs(0.8, counts.accuracy(), 1e-12);
    try std.testing.expectApproxEqAbs(2.0 / 3.0, counts.precision(), 1e-12);
    try std.testing.expectApproxEqAbs(2.0 / 3.0, counts.recall(), 1e-12);
    // 21 pairs of a yes and a no. Only 0.4 against 0.7 goes wrong.
    try std.testing.expectApproxEqAbs(20.0 / 21.0, area(&scores, &answers), 1e-12);
}

test "always no: 99% right, and it finds nothing" {
    const scores: [1000]f64 = @splat(0);
    var answers: [1000]bool = @splat(false);
    for (0..10) |i| answers[100 * i] = true;
    const counts: Counts = .of(&scores, &answers, 0.5);
    try std.testing.expectApproxEqAbs(0.99, counts.accuracy(), 1e-12);
    try std.testing.expectEqual(0, counts.recall());
    try std.testing.expectEqual(0, counts.precision());
    try std.testing.expectEqual(0.5, area(&scores, &answers));
}

test "a lower line never finds fewer, and the scores are honest probabilities" {
    var prng: std.Random.DefaultPrng = .init(17);
    var scores: [20_000]f64 = undefined;
    var answers: [20_000]bool = undefined;
    payments(prng.random(), 0.1, &scores, &answers);
    var last: f64 = 1;
    for (0..100) |i| {
        const recall = Counts.of(&scores, &answers, @as(f64, @floatFromInt(i)) / 100).recall();
        try std.testing.expect(recall <= last);
        last = recall;
    }
    // Among all payments with a score between 0.4 and 0.6, about half are fraud.
    var yes: f64 = 0;
    var all: f64 = 0;
    for (scores, answers) |score, answer| if (score > 0.4 and score < 0.6) {
        all += 1;
        if (answer) yes += 1;
    };
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), yes / all, 0.08);
}

test "calling everything fraud, and calling nothing fraud, are both considered" {
    // `Counts.of` calls a payment fraud when its score is above the line, so with scores sitting exactly on the
    // ends of the range neither flat answer is reachable from inside it. Both of these used to cost 2.

    // Two honest payments both scored 1: only a line of 1 leaves them alone.
    const high = [_]f64{ 1, 1 };
    const honest = [_]bool{ false, false };
    const nothing = cheapest(&high, &honest, 1, 1);
    try std.testing.expectEqual(@as(f64, 0), nothing.cost);
    try std.testing.expectEqual(@as(f64, 1), nothing.line);

    // Two frauds both scored 0: only a line below 0 catches them.
    const low = [_]f64{ 0, 0 };
    const fraud = [_]bool{ true, true };
    const everything = cheapest(&low, &fraud, 1, 1);
    try std.testing.expectEqual(@as(f64, 0), everything.cost);
    try std.testing.expect(everything.line < 0);
}

test "if a miss costs 20 times as much, the cheapest line is far below a half" {
    var prng: std.Random.DefaultPrng = .init(18);
    var scores: [20_000]f64 = undefined;
    var answers: [20_000]bool = undefined;
    payments(prng.random(), 0.05, &scores, &answers);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), cheapest(&scores, &answers, 1, 1).line, 0.2);
    try std.testing.expect(cheapest(&scores, &answers, 20, 1).line < 0.15);
}
// #endregion test
