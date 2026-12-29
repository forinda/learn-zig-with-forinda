//! Reference solutions for the practice problems of stage 10.
//!
//! Three greedy, three games. Each greedy one names the swap that proves it; each game one says which of the
//! three tools it needs - the xor rule, a table, or Grundy numbers - and why the other two do not fit.

const std = @import("std");
const nim = @import("nim.zig");
const grundy = @import("grundy.zig");
const positions = @import("positions.zig");

// #region deadlines
/// Problem 1. Each job takes one unit of time and must finish by its deadline; a job finished late earns
/// nothing. Maximise the number of jobs done.
///
/// The exchange argument: sort by deadline and schedule greedily, but when a job will not fit, drop the
/// LONGEST job scheduled so far rather than refusing the new one. Swapping a long job out for a short one
/// never reduces the count and never makes a later deadline harder, so an optimal answer can always be
/// rearranged to agree.
///
/// Here every job takes one unit, which makes the swap trivial and the answer a sort plus a counter.
pub fn mostJobsByDeadline(deadlines: []u64) usize {
    std.mem.sort(u64, deadlines, {}, std.sort.asc(u64));
    var time: u64 = 0;
    var done: usize = 0;
    for (deadlines) |d| {
        if (time + 1 <= d) {
            time += 1;
            done += 1;
        }
    }
    return done;
}
// #endregion deadlines

// #region boats
/// Problem 2. Pair people into boats holding at most two and at most `limit` total weight. Fewest boats.
///
/// Two pointers from the ends: the heaviest person needs a boat regardless, and pairing them with the lightest
/// who fits is safe. The swap: if an optimal answer pairs the heaviest with someone else, swapping that someone
/// for the lightest keeps every pair legal, because the lightest fits anywhere the other did.
pub fn fewestBoats(weights: []u64, limit: u64) usize {
    std.mem.sort(u64, weights, {}, std.sort.asc(u64));
    var low: usize = 0;
    var high: usize = weights.len;
    var boats: usize = 0;
    while (low < high) {
        high -= 1;
        boats += 1;
        if (low < high and weights[low] + weights[high] <= limit) low += 1;
    }
    return boats;
}
// #endregion boats

/// Problem 3. The largest number of non-overlapping intervals, by earliest end. Step 55's function, and the
/// proof is there.
pub fn mostIntervals(intervals: [][2]i64) usize {
    const Ctx = struct {
        fn byEnd(_: void, a: [2]i64, b: [2]i64) bool {
            return a[1] < b[1];
        }
    };
    std.mem.sort([2]i64, intervals, {}, Ctx.byEnd);
    var count: usize = 0;
    var last: i64 = std.math.minInt(i64);
    for (intervals) |iv| {
        if (iv[0] >= last) {
            count += 1;
            last = iv[1];
        }
    }
    return count;
}

/// Problem 4. Nim with a billion stones a pile. Step 57's rule, which is the only one that works at that size.
pub fn nimWinner(piles: []const u64) bool {
    return nim.firstPlayerWins(piles);
}

// #region staircase
/// Problem 5. Staircase Nim: stones sit on numbered stairs, and a move slides any number of stones from stair
/// `i` down to stair `i-1`. Stones on stair 0 are out of play. A player unable to move loses.
///
/// The answer is the nim-sum of the ODD-numbered stairs only, and the even ones genuinely do not matter.
///
/// Why: a move from an odd stair to an even one is a Nim move on the odd-stair position. A move from an even
/// stair to an odd one ADDS to the odd position, which looks like it should break everything - but the
/// opponent can simply move those same stones down again, restoring the odd-stair nim-sum to what it was. So a
/// player with nim-sum zero on the odd stairs can always answer, and the even stairs are a delaying tactic with
/// no effect on the result.
pub fn staircaseWins(stairs: []const u64) bool {
    var s: u64 = 0;
    var i: usize = 1;
    while (i < stairs.len) : (i += 2) s ^= stairs[i];
    return s != 0;
}
// #endregion staircase

// #region mock
/// Problem 6. A game where a move takes 1, 2 or 3 stones from a pile, played on several piles at once, with
/// piles up to 10^18.
///
/// The win/lose table of step 58 cannot answer it - several piles means the position is a multiset. The xor
/// rule of step 57 does not apply directly either, since the moves are not Nim's. Grundy numbers are the tool:
/// the number of a pile of k is k mod 4, and the position is the exclusive-or of those.
pub fn limitedTakeWins(piles: []const u64) bool {
    var s: u64 = 0;
    for (piles) |p| s ^= p % 4;
    return s != 0;
}
// #endregion mock

const testing = std.testing;

test "problem 1: unit jobs with deadlines" {
    var deadlines = [_]u64{ 1, 1, 1, 3, 3 };
    // Deadlines 1,1,1,3,3: one job by time 1, then two more by time 3. Three in total.
    try testing.expectEqual(@as(usize, 3), mostJobsByDeadline(&deadlines));
}

test "problem 2: boats" {
    var weights = [_]u64{ 50, 50, 70, 80 };
    // Limit 100: 50+50 in one boat, then 70 and 80 alone. Three boats.
    try testing.expectEqual(@as(usize, 3), fewestBoats(&weights, 100));

    var light = [_]u64{ 10, 20, 30, 40 };
    try testing.expectEqual(@as(usize, 2), fewestBoats(&light, 100));
}

// #region cross
test "problem 2 agrees with trying every pairing" {
    var rng = std.Random.DefaultPrng.init(1919);
    const r = rng.random();

    for (0..2000) |_| {
        const n = r.intRangeAtMost(usize, 1, 8);
        var weights: [8]u64 = undefined;
        for (weights[0..n]) |*w| w.* = r.intRangeAtMost(u64, 1, 100);
        const limit = r.intRangeAtMost(u64, 100, 200);

        var copy: [8]u64 = undefined;
        @memcpy(copy[0..n], weights[0..n]);
        const greedy = fewestBoats(copy[0..n], limit);

        var used: [8]bool = @splat(false);
        const best = bestBoats(weights[0..n], &used, limit);
        try testing.expectEqual(best, greedy);
    }
}

/// Every pairing, by recursion: take the first unused person, and either put them alone or with each later
/// person who fits.
fn bestBoats(weights: []const u64, used: []bool, limit: u64) usize {
    var first: ?usize = null;
    for (weights, 0..) |_, i| {
        if (!used[i]) {
            first = i;
            break;
        }
    }
    const a = first orelse return 0;

    used[a] = true;
    var best = 1 + bestBoats(weights, used, limit); // alone
    for (a + 1..weights.len) |b| {
        if (!used[b] and weights[a] + weights[b] <= limit) {
            used[b] = true;
            best = @min(best, 1 + bestBoats(weights, used, limit));
            used[b] = false;
        }
    }
    used[a] = false;
    return best;
}

test "problem 5: staircase Nim agrees with searching the game tree" {
    var rng = std.Random.DefaultPrng.init(2121);
    const r = rng.random();

    for (0..1500) |_| {
        const n = r.intRangeAtMost(usize, 1, 4);
        var stairs: [4]u64 = undefined;
        for (stairs[0..n]) |*s| s.* = r.intRangeAtMost(u64, 0, 4);

        var scratch: [4]u64 = undefined;
        @memcpy(scratch[0..n], stairs[0..n]);
        try testing.expectEqual(searchStaircase(scratch[0..n]), staircaseWins(stairs[0..n]));
    }
}

fn searchStaircase(stairs: []u64) bool {
    var i: usize = 1;
    while (i < stairs.len) : (i += 1) {
        var take: u64 = 1;
        while (take <= stairs[i]) : (take += 1) {
            stairs[i] -= take;
            stairs[i - 1] += take;
            const opponent_wins = searchStaircase(stairs);
            stairs[i] += take;
            stairs[i - 1] -= take;
            if (!opponent_wins) return true;
        }
    }
    return false;
}

test "problem 6: the Grundy numbers really are k mod 4, and the sum rule follows" {
    var g: [41]u64 = undefined;
    grundy.subtractionGrundy(&[_]u64{ 1, 2, 3 }, &g);
    for (0..41) |k| try testing.expectEqual(@as(u64, k % 4), g[k]);

    var rng = std.Random.DefaultPrng.init(2222);
    const r = rng.random();
    for (0..2000) |_| {
        const n = r.intRangeAtMost(usize, 1, 3);
        var piles: [3]u64 = undefined;
        var numbers: [3]u64 = undefined;
        for (0..n) |i| {
            piles[i] = r.intRangeAtMost(u64, 0, 20);
            numbers[i] = g[piles[i]];
        }
        try testing.expectEqual(grundy.sumWins(numbers[0..n]), limitedTakeWins(piles[0..n]));
    }
}

test "problem 1 agrees with trying every subset" {
    var rng = std.Random.DefaultPrng.init(2323);
    const r = rng.random();

    for (0..2000) |_| {
        const n = r.intRangeAtMost(usize, 1, 10);
        var deadlines: [10]u64 = undefined;
        for (deadlines[0..n]) |*d| d.* = r.intRangeAtMost(u64, 1, 8);

        var copy: [10]u64 = undefined;
        @memcpy(copy[0..n], deadlines[0..n]);
        const greedy = mostJobsByDeadline(copy[0..n]);

        // Every subset: a subset is feasible if, sorted by deadline, the i-th job finishes by its deadline.
        var best: usize = 0;
        var mask: u32 = 0;
        while (mask < @as(u32, 1) << @intCast(n)) : (mask += 1) {
            var chosen: [10]u64 = undefined;
            var count: usize = 0;
            for (0..n) |k| {
                if (mask & (@as(u32, 1) << @intCast(k)) != 0) {
                    chosen[count] = deadlines[k];
                    count += 1;
                }
            }
            std.mem.sort(u64, chosen[0..count], {}, std.sort.asc(u64));
            var ok = true;
            for (chosen[0..count], 0..) |d, idx| {
                if (idx + 1 > d) ok = false;
            }
            if (ok) best = @max(best, count);
        }
        try testing.expectEqual(best, greedy);
    }
}
// #endregion cross

test "problem 4: Nim at contest sizes" {
    try testing.expect(nimWinner(&[_]u64{ 1_000_000_000, 999_999_999 }));
    try testing.expect(!nimWinner(&[_]u64{ 1_000_000_000, 1_000_000_000 }));
}

test "problem 5: the even stairs really do not matter" {
    // Stair 0 is out of play, stair 1 is odd, stair 2 is even.
    try testing.expect(staircaseWins(&[_]u64{ 0, 3, 0 }));
    try testing.expect(staircaseWins(&[_]u64{ 0, 3, 99 })); // the even stair changes nothing
    try testing.expect(!staircaseWins(&[_]u64{ 0, 0, 99 }));
    try testing.expect(!staircaseWins(&[_]u64{ 5, 0, 7 })); // stair 0 is out of play too
}
