//! Interval problems: the family where the state is a range, and the loop order is over **lengths**.
//!
//! A row of piles. Merging two neighbouring piles costs the sum of the two. Merge everything into one pile, as
//! cheaply as possible.
//!
//! The state is a range - "the cheapest way to merge piles lo..hi into one" - and the recurrence tries every
//! place to make the final merge. That last choice is the shape of the whole family: the answer for a range is
//! the best over every way of splitting it.
//!
//! The loop order follows from the recurrence rather than being invented. A range of length L is answered in
//! terms of strictly shorter ranges, so filling by increasing length means everything needed is already there.
//! Looping over `lo` and `hi` directly, in either order, reads cells that have not been written.

const std = @import("std");

// #region recurrence
/// The recurrence.
///
///     cheapest(lo, hi) = 0                                                 a single pile costs nothing
///     cheapest(lo, hi) = sum(lo..hi) + min over mid in lo..hi-1 of
///                            cheapest(lo, mid) + cheapest(mid + 1, hi)
///
/// The `sum(lo..hi)` term is outside the minimum, because the final merge joins two piles that between them
/// hold everything in the range however the range was split. Only the order of the earlier merges is in doubt.
pub fn slow(piles: []const u64, lo: usize, hi: usize) u64 {
    if (lo >= hi) return 0;
    var total: u64 = 0;
    for (piles[lo .. hi + 1]) |p| total += p;

    var best: u64 = std.math.maxInt(u64);
    for (lo..hi) |mid| {
        best = @min(best, slow(piles, lo, mid) + slow(piles, mid + 1, hi));
    }
    return total + best;
}
// #endregion recurrence

// #region loop
/// The same recurrence as a loop, filling by increasing range length.
///
/// `table[lo * n + hi]` is the answer for that range. `prefix` makes `sum(lo..hi)` a subtraction rather than a
/// loop, which is stage 3's prefix table doing a job inside stage 6's algorithm.
///
/// O(n^3) time and O(n^2) memory, and both are worth saying out loud before writing it: at n = 500 that is
/// 125 million steps and 2 MB, which is fine, and at n = 5000 it is 125 billion and 200 MB, which is not.
pub fn cheapest(piles: []const u64, table: []u64, prefix: []u64) u64 {
    const n = piles.len;
    if (n == 0) return 0;
    std.debug.assert(table.len == n * n and prefix.len == n + 1);

    prefix[0] = 0;
    for (piles, 0..) |p, i| prefix[i + 1] = prefix[i] + p;

    for (0..n) |i| table[i * n + i] = 0;

    var length: usize = 2;
    while (length <= n) : (length += 1) {
        var lo: usize = 0;
        while (lo + length <= n) : (lo += 1) {
            const hi = lo + length - 1;
            var best: u64 = std.math.maxInt(u64);
            for (lo..hi) |mid| {
                const left = table[lo * n + mid];
                const right = table[(mid + 1) * n + hi];
                best = @min(best, left + right);
            }
            table[lo * n + hi] = best + (prefix[hi + 1] - prefix[lo]);
        }
    }
    return table[0 * n + (n - 1)];
}
// #endregion loop

const testing = std.testing;

test "two piles cost their sum; one pile costs nothing" {
    var table: [4]u64 = undefined;
    var prefix: [3]u64 = undefined;
    try testing.expectEqual(@as(u64, 7), cheapest(&[_]u64{ 3, 4 }, &table, &prefix));
    try testing.expectEqual(@as(u64, 0), cheapest(&[_]u64{5}, table[0..1], prefix[0..2]));
    try testing.expectEqual(@as(u64, 0), cheapest(&[_]u64{}, table[0..0], prefix[0..1]));
}

// #region worked
test "a worked example where the order matters" {
    // 1 2 3: merging (1,2) then 3 costs 3 + 6 = 9. Merging 1 then (2,3) costs 5 + 6 = 11.
    const piles = [_]u64{ 1, 2, 3 };
    var table: [9]u64 = undefined;
    var prefix: [4]u64 = undefined;
    try testing.expectEqual(@as(u64, 9), cheapest(&piles, &table, &prefix));
}
// #endregion worked

test "equal piles cost the same whichever way they are split" {
    const piles = [_]u64{ 1, 1, 1, 1 };
    var table: [16]u64 = undefined;
    var prefix: [5]u64 = undefined;
    // Any balanced order: (1+1) + (1+1) + 4 = 2 + 2 + 4 = 8.
    try testing.expectEqual(@as(u64, 8), cheapest(&piles, &table, &prefix));
}

// #region cross
test "the loop agrees with the recurrence it came from" {
    var rng = std.Random.DefaultPrng.init(1357);
    const r = rng.random();

    for (0..400) |_| {
        var piles: [9]u64 = undefined;
        const n = r.intRangeAtMost(usize, 1, 9);
        for (piles[0..n]) |*p| p.* = r.intRangeAtMost(u64, 0, 20);

        var table: [81]u64 = undefined;
        var prefix: [10]u64 = undefined;
        const got = cheapest(piles[0..n], table[0 .. n * n], prefix[0 .. n + 1]);
        const spec = slow(piles[0..n], 0, n - 1);
        try testing.expectEqual(spec, got);
    }
}

// Greedily merging the two smallest neighbours looks right and is not. The check here is that the loop
// is at least as good as greedy on every case, and strictly better on some - which is a weaker claim than
// comparing against the recurrence, but it catches a different kind of mistake: an answer that is too low.
test "the answer is never worse than merging the cheapest neighbouring pair each time" {
    var rng = std.Random.DefaultPrng.init(2468);
    const r = rng.random();
    var strictly_better: u32 = 0;

    for (0..400) |_| {
        var piles: [8]u64 = undefined;
        const n = r.intRangeAtMost(usize, 2, 8);
        for (piles[0..n]) |*p| p.* = r.intRangeAtMost(u64, 1, 20);

        var table: [64]u64 = undefined;
        var prefix: [9]u64 = undefined;
        const best = cheapest(piles[0..n], table[0 .. n * n], prefix[0 .. n + 1]);

        // Greedy: repeatedly merge the cheapest neighbouring pair.
        var work: [8]u64 = undefined;
        @memcpy(work[0..n], piles[0..n]);
        var left = n;
        var greedy: u64 = 0;
        while (left > 1) {
            var at: usize = 0;
            var lowest: u64 = std.math.maxInt(u64);
            for (0..left - 1) |i| {
                if (work[i] + work[i + 1] < lowest) {
                    lowest = work[i] + work[i + 1];
                    at = i;
                }
            }
            greedy += lowest;
            work[at] = lowest;
            for (at + 1..left - 1) |i| work[i] = work[i + 1];
            left -= 1;
        }

        try testing.expect(best <= greedy);
        if (best < greedy) strictly_better += 1;
    }
    // If greedy were optimal this would be zero, and the whole step would be pointless.
    try testing.expect(strictly_better > 0);
}
// #endregion cross
