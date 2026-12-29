//! Winning and losing positions, computed backwards.
//!
//! Nim had a formula. Most games do not, and the fallback is a definition applied in order:
//!
//! - A position with no moves is **losing** for the player to move.
//! - A position is **winning** if some move leads to a losing position.
//! - A position is **losing** if every move leads to a winning position.
//!
//! That is a recurrence, so it is stage 6's loop: fill a table from the smallest position upwards and each
//! answer depends only on answers already filled. The whole technique is one array and two loops.
//!
//! What makes this worth a step rather than a line is the pattern that often appears in the table. A table of a
//! million entries is useless at 10^18, but a table of a thousand usually SHOWS you the rule - and once you can
//! state the rule, you can prove it and drop the table.

const std = @import("std");

// #region subtraction
/// The subtraction game: a single pile, and a player may remove any amount in `allowed`.
///
/// Fills `win[0..n+1]` where `win[k]` is whether the player facing a pile of `k` stones wins.
pub fn subtractionGame(allowed: []const u64, win: []bool) void {
    win[0] = false; // no stones: no move, so the player to move has lost
    for (1..win.len) |k| {
        win[k] = false;
        for (allowed) |a| {
            if (a <= k and !win[k - a]) {
                win[k] = true; // one move to a losing position is enough
                break;
            }
        }
    }
}

/// The length of the repeating pattern in a win/lose table, or null if none is apparent.
///
/// A subtraction game with a largest allowed move `m` must repeat with some period: the answer at `k` depends
/// only on the previous `m` entries, so once a window of `m` entries recurs, everything after it recurs too.
/// This finds the shortest period that holds for the whole table, which is how you turn a table into a rule.
pub fn findPeriod(win: []const bool, max_move: usize) ?usize {
    var period: usize = 1;
    while (period <= win.len / 2) : (period += 1) {
        var ok = true;
        // Check from max_move onwards: the start of the table can differ from the steady pattern.
        for (max_move..win.len - period) |k| {
            if (win[k] != win[k + period]) ok = false;
        }
        if (ok) return period;
    }
    return null;
}
// #endregion subtraction

// #region stairs
/// Two piles, and a move takes one stone from either pile or one from each.
///
/// The losing positions turn out to be the pairs where both counts are even - and the table shows that long
/// before any proof does, which is the point of computing one.
pub fn twoPileGame(a: usize, b: usize, win: []bool, stride: usize) void {
    for (0..a + 1) |i| {
        for (0..b + 1) |j| {
            var w = false;
            if (i > 0 and !win[(i - 1) * stride + j]) w = true;
            if (j > 0 and !win[i * stride + (j - 1)]) w = true;
            if (i > 0 and j > 0 and !win[(i - 1) * stride + (j - 1)]) w = true;
            win[i * stride + j] = w;
        }
    }
}
// #endregion stairs

const testing = std.testing;

// #region worked
test "the subtraction game {1,2,3}: losing exactly on multiples of four" {
    var win: [41]bool = undefined;
    subtractionGame(&[_]u64{ 1, 2, 3 }, &win);

    for (0..41) |k| {
        try testing.expectEqual(k % 4 != 0, win[k]);
    }

    // And the period the table shows is the rule.
    try testing.expectEqual(@as(?usize, 4), findPeriod(&win, 3));
}

test "the subtraction game {1,3,4}: a period of seven, which is not obvious" {
    var win: [71]bool = undefined;
    subtractionGame(&[_]u64{ 1, 3, 4 }, &win);

    // Losing positions are k mod 7 in {0, 2}. Nothing about {1,3,4} suggests seven.
    for (0..71) |k| {
        const losing = (k % 7 == 0) or (k % 7 == 2);
        try testing.expectEqual(!losing, win[k]);
    }
    try testing.expectEqual(@as(?usize, 7), findPeriod(&win, 4));
}
// #endregion worked

test "two piles: losing exactly when both are even" {
    const n = 21;
    var win: [n * n]bool = undefined;
    twoPileGame(n - 1, n - 1, &win, n);

    for (0..n) |i| {
        for (0..n) |j| {
            const losing = i % 2 == 0 and j % 2 == 0;
            try testing.expectEqual(!losing, win[i * n + j]);
        }
    }
}

// #region cross
test "the table agrees with searching the game tree, for every small pile" {
    const allowed = [_]u64{ 2, 3, 5 };
    var win: [31]bool = undefined;
    subtractionGame(&allowed, &win);

    for (0..31) |k| {
        try testing.expectEqual(searchWins(&allowed, k), win[k]);
    }
}

/// The definition, applied directly and exponentially.
fn searchWins(allowed: []const u64, pile: usize) bool {
    for (allowed) |a| {
        if (a <= pile and !searchWins(allowed, pile - a)) return true;
    }
    return false;
}

test "the period a table shows really does continue" {
    var rng = std.Random.DefaultPrng.init(1616);
    const r = rng.random();

    for (0..300) |_| {
        const count = r.intRangeAtMost(usize, 1, 4);
        var allowed: [4]u64 = undefined;
        var max: usize = 0;
        for (allowed[0..count]) |*a| {
            a.* = r.intRangeAtMost(u64, 1, 9);
            max = @max(max, @as(usize, @intCast(a.*)));
        }

        // Find the period in a short table, then check it against a much longer one. A period that holds for
        // 200 entries and fails at 400 would make the whole technique unsound, so this is the claim to test.
        var short: [201]bool = undefined;
        subtractionGame(allowed[0..count], &short);
        const period = findPeriod(&short, max) orelse continue;

        var long: [801]bool = undefined;
        subtractionGame(allowed[0..count], &long);
        for (max..801 - period) |k| {
            try testing.expectEqual(long[k], long[k + period]);
        }
    }
}
// #endregion cross
