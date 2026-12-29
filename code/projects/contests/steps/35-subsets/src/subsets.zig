//! Two families where the state is not an index into anything: **a set of things already done**, and
//! **a position in a number's digits**.
//!
//! Both are here together because they share the lesson. In the first four families the state was a place in
//! the input - an item number, a position, a cell, a range. Here it is a description of what has happened so
//! far, and recognising that a problem's state is a *set* or a *prefix of digits* is the whole difficulty.

const std = @import("std");

// #region bitmask
/// Visit every one of `n` places exactly once, starting and ending at place 0, as cheaply as possible.
///
/// The state is the set of places already visited, plus where you are now. A set of up to 20 places fits in a
/// `u32`, one bit each, which is what makes the table addressable at all.
///
///     best(done, at) = the cheapest way to visit the places not in `done`, starting from `at`
///     best(all, at)  = cost(at, 0)                                 everything done, go home
///     best(done, at) = min over next not in done of
///                          cost(at, next) + best(done | bit(next), next)
///
/// The table is `2^n * n` cells, and that is the number to work out before writing anything. At n = 20 it is
/// 20 million cells and the loop is 2^20 * 20 * 20 = 400 million steps: possible. At n = 25 it is 800 million
/// cells, which no contest allows.
pub fn shortestTour(n: u5, cost: []const u64, table: []u64) u64 {
    const places: usize = @as(usize, 1) << n;
    std.debug.assert(cost.len == @as(usize, n) * n and table.len == places * n);
    const far = std.math.maxInt(u64) / 4;
    @memset(table, far);

    const all = places - 1;
    for (0..n) |at| table[all * n + at] = cost[at * n + 0];

    // Sets are filled in decreasing order, because `done | bit(next)` is always larger than `done`.
    var done = all;
    while (done > 0) {
        done -= 1;
        for (0..n) |at| {
            if (done & (@as(usize, 1) << @intCast(at)) == 0 and at != 0) continue;
            var best: u64 = far;
            for (0..n) |next| {
                if (done & (@as(usize, 1) << @intCast(next)) != 0) continue;
                const rest = table[(done | (@as(usize, 1) << @intCast(next))) * n + next];
                if (rest >= far) continue;
                best = @min(best, cost[at * n + next] + rest);
            }
            table[done * n + at] = best;
        }
    }
    return table[(@as(usize, 1) << 0) * n + 0];
}
// #endregion bitmask

// #region digits
/// How many numbers from 0 to `limit` have no two equal digits next to each other.
///
/// The state is a position in the digits, the previous digit, and **two flags**:
///
/// - `free`: whether the number built so far is already strictly below `limit`'s prefix. While it still
///   matches, the next digit is capped by `limit`'s. Leaving this out makes the count simply wrong.
/// - `started`: whether a non-zero digit has been written yet. Short numbers are padded with leading zeros, so
///   without this flag the number 0 is written as `00` and fails its own no-repeat test. That is not a corner
///   case to patch afterwards - it is what the state has to say to be a state at all.
///
///     count(i, prev, free, started) = how many ways to fill digits i.. given all four
///
/// The table is `digits * 11 * 2 * 2`, which for a 19-digit number is 836 cells. The input's *value* can be
/// 10^18 and the table is still tiny, which is the whole reason this family exists.
pub fn countNoRepeats(limit: u64) u64 {
    var digits: [20]u8 = undefined;
    var len: usize = 0;
    var x = limit;
    if (x == 0) {
        digits[0] = 0;
        len = 1;
    }
    while (x > 0) : (x /= 10) {
        digits[len] = @intCast(x % 10);
        len += 1;
    }
    std.mem.reverse(u8, digits[0..len]);

    var table: [21][11][2][2]u64 = undefined;
    var filled: [21][11][2][2]bool = undefined;
    for (&filled) |*a| for (a) |*b| for (b) |*c| @memset(c, false);

    return walk(digits[0..len], 0, 0, false, false, &table, &filled);
}

fn walk(
    digits: []const u8,
    i: usize,
    prev: usize, // 0 means "no digit yet"; otherwise the previous digit plus one
    free: bool,
    started: bool,
    table: *[21][11][2][2]u64,
    filled: *[21][11][2][2]bool,
) u64 {
    if (i == digits.len) return 1;
    const f: usize = if (free) 1 else 0;
    const st: usize = if (started) 1 else 0;
    if (filled[i][prev][f][st]) return table[i][prev][f][st];

    const top: u8 = if (free) 9 else digits[i];
    var total: u64 = 0;
    var d: u8 = 0;
    while (d <= top) : (d += 1) {
        if (prev != 0 and prev - 1 == d) continue; // no two equal digits next to each other
        const now_started = started or d != 0;
        // A leading zero is not a digit of the number yet, so it leaves `prev` unset.
        const next_prev: usize = if (now_started) @as(usize, d) + 1 else 0;
        total += walk(digits, i + 1, next_prev, free or d < top, now_started, table, filled);
    }

    filled[i][prev][f][st] = true;
    table[i][prev][f][st] = total;
    return total;
}

// #endregion digits

const testing = std.testing;

/// The tour, by trying every order, for the tests to check against.
fn tourSpec(n: usize, cost: []const u64, visited: u32, at: usize, left: usize) u64 {
    if (left == 0) return cost[at * n + 0];
    var best: u64 = std.math.maxInt(u64) / 4;
    for (0..n) |next| {
        if (visited & (@as(u32, 1) << @intCast(next)) != 0) continue;
        const rest = tourSpec(n, cost, visited | (@as(u32, 1) << @intCast(next)), next, left - 1);
        best = @min(best, cost[at * n + next] + rest);
    }
    return best;
}

test "a tour of three places is forced, and costs the triangle" {
    // 0-1 is 1, 1-2 is 2, 2-0 is 3. The only tour costs 6 either way round.
    const n = 3;
    const cost = [_]u64{
        0, 1, 3,
        1, 0, 2,
        3, 2, 0,
    };
    var table: [8 * n]u64 = undefined;
    try testing.expectEqual(@as(u64, 6), shortestTour(n, &cost, &table));
}

// #region tourcross
test "the bitmask table agrees with trying every order" {
    var rng = std.Random.DefaultPrng.init(13579);
    const r = rng.random();

    for (0..200) |_| {
        const n: u5 = @intCast(r.intRangeAtMost(u8, 2, 8));
        var cost: [64]u64 = undefined;
        for (0..n) |a| for (0..n) |b| {
            cost[a * n + b] = if (a == b) 0 else r.intRangeAtMost(u64, 1, 50);
        };

        var table: [256 * 8]u64 = undefined;
        const places = @as(usize, 1) << n;
        const got = shortestTour(n, cost[0 .. @as(usize, n) * n], table[0 .. places * n]);
        const spec = tourSpec(n, cost[0 .. @as(usize, n) * n], 1, 0, n - 1);
        try testing.expectEqual(spec, got);
    }
}
// #endregion tourcross

test "counting numbers with no two equal digits in a row, by hand" {
    // 0..9 all qualify: 10.
    try testing.expectEqual(@as(u64, 10), countNoRepeats(9));
    // 10..19: 11 is out, so 9 more. Total 19.
    try testing.expectEqual(@as(u64, 19), countNoRepeats(19));
    // 0 alone.
    try testing.expectEqual(@as(u64, 1), countNoRepeats(0));
}

// #region digitcross
test "the digit table agrees with counting one number at a time" {
    // The slow way is available up to a few million, which is far enough to be convincing.
    for ([_]u64{ 0, 1, 9, 10, 11, 99, 100, 1000, 9999, 12345, 100_000, 523_456 }) |limit| {
        var brute: u64 = 0;
        var x: u64 = 0;
        while (x <= limit) : (x += 1) {
            if (noRepeats(x)) brute += 1;
        }
        try testing.expectEqual(brute, countNoRepeats(limit));
    }
}

/// Does `x`, written out, have no two equal digits next to each other?
fn noRepeats(x: u64) bool {
    if (x < 10) return true;
    var n = x;
    var last: u8 = @intCast(n % 10);
    n /= 10;
    while (n > 0) : (n /= 10) {
        const d: u8 = @intCast(n % 10);
        if (d == last) return false;
        last = d;
    }
    return true;
}

test "the free flag is not optional" {
    // 20 has digits 2 and 0, and the cap on the second digit only applies while the first is still 2.
    // Dropping the flag would count 21..29 as allowed, giving 29 instead of 20.
    try testing.expectEqual(@as(u64, 20), countNoRepeats(20));
}
// #endregion digitcross
