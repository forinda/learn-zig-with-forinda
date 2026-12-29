//! Grundy numbers: every impartial game is Nim in disguise.
//!
//! Step 58 answered "does the player to move win" for one game. That is not enough for a game made of several
//! independent parts - several piles, several heaps, several boards - because a sum of two lost games is not
//! necessarily lost, and a win/lose table cannot tell you which.
//!
//! The Sprague-Grundy theorem says each position of an impartial game has a number, and a position made of
//! independent parts behaves exactly like a Nim position whose pile sizes are those numbers. So the whole of
//! step 57 applies to every impartial game, once you can compute the numbers.
//!
//! The number of a position is the **mex** - the minimum excluded value - of the numbers of its options.

const std = @import("std");

// #region mex
/// The minimum non-negative integer not in `values`.
///
/// Why mex and not something else: the two facts a Grundy number has to satisfy are that from a position with
/// number g you can move to one with any smaller number (so an opponent cannot escape), and that you cannot
/// move to another position with number g (so you cannot stall). The mex is exactly the smallest value with
/// both properties: everything below it appears among the options, and it itself does not.
///
/// A number of zero therefore means a lost position, which is how this generalises step 58 rather than
/// replacing it.
pub fn mex(values: []const u64) u64 {
    var seen: [64]bool = @splat(false);
    for (values) |v| {
        if (v < seen.len) seen[v] = true;
    }
    for (seen, 0..) |s, i| {
        if (!s) return i;
    }
    return seen.len;
}
// #endregion mex

// #region subtraction
/// Grundy numbers for a subtraction game, filled from the bottom.
pub fn subtractionGrundy(allowed: []const u64, g: []u64) void {
    for (0..g.len) |k| {
        var options: [16]u64 = undefined;
        var count: usize = 0;
        for (allowed) |a| {
            if (a <= k) {
                options[count] = g[k - a];
                count += 1;
            }
        }
        g[k] = mex(options[0..count]);
    }
}
// #endregion subtraction

// #region sum
/// Does the player to move win a position made of several independent games?
///
/// The exclusive-or of the Grundy numbers, which is step 57 applied to numbers rather than stones.
pub fn sumWins(numbers: []const u64) bool {
    var s: u64 = 0;
    for (numbers) |n| s ^= n;
    return s != 0;
}
// #endregion sum

// #region split
/// A game where a move splits a pile into two unequal non-empty parts, and a player unable to move loses.
///
/// Known as Grundy's game, and the reason it is here is that the win/lose table is useless for it: the
/// positions are multisets of piles, so a single-pile table cannot answer a multi-pile question. The Grundy
/// numbers can, because the parts are independent.
pub fn grundysGame(g: []u64) void {
    for (0..g.len) |n| {
        var options: [64]u64 = undefined;
        var count: usize = 0;
        var a: usize = 1;
        while (a * 2 < n) : (a += 1) {
            // Split n into a and n-a, with a < n-a. The two parts are independent, so the position's number
            // is the exclusive-or of theirs.
            if (count < options.len) {
                options[count] = g[a] ^ g[n - a];
                count += 1;
            }
        }
        g[n] = mex(options[0..count]);
    }
}
// #endregion split

const testing = std.testing;

test "mex, by hand" {
    try testing.expectEqual(@as(u64, 0), mex(&[_]u64{}));
    try testing.expectEqual(@as(u64, 1), mex(&[_]u64{0}));
    try testing.expectEqual(@as(u64, 0), mex(&[_]u64{ 1, 2, 3 }));
    try testing.expectEqual(@as(u64, 2), mex(&[_]u64{ 0, 1, 3, 4 }));
    try testing.expectEqual(@as(u64, 3), mex(&[_]u64{ 2, 0, 1, 1, 0 })); // duplicates do not matter
}

// #region worked
test "the subtraction game {1,2,3}: the number is k mod 4" {
    var g: [41]u64 = undefined;
    subtractionGrundy(&[_]u64{ 1, 2, 3 }, &g);
    for (0..41) |k| {
        try testing.expectEqual(@as(u64, k % 4), g[k]);
    }

    // And a zero is exactly a lost position, which is step 58's answer recovered from this one.
    for (0..41) |k| {
        try testing.expectEqual(k % 4 == 0, g[k] == 0);
    }
}

test "three piles of a subtraction game: the exclusive-or decides it" {
    var g: [41]u64 = undefined;
    subtractionGrundy(&[_]u64{ 1, 2, 3 }, &g);

    // Piles of 4, 8 and 12 are each individually lost - and the sum is lost too, since 0 xor 0 xor 0 = 0.
    try testing.expect(!sumWins(&[_]u64{ g[4], g[8], g[12] }));
    // Piles of 5, 8 and 12: the first has number 1, so the sum is won.
    try testing.expect(sumWins(&[_]u64{ g[5], g[8], g[12] }));
    // Two piles of 5: numbers 1 and 1, exclusive-or zero, so LOST - even though each one alone is won.
    try testing.expect(sumWins(&[_]u64{g[5]}));
    try testing.expect(!sumWins(&[_]u64{ g[5], g[5] }));
}
// #endregion worked

test "Nim's own Grundy number is the pile size" {
    // A Nim pile of k can move to any smaller pile, so its number is mex{0..k-1} = k. The theorem then says
    // every impartial game reduces to Nim, which is why step 57's rule was the general one all along.
    var g: [21]u64 = undefined;
    for (0..21) |k| {
        var options: [21]u64 = undefined;
        for (0..k) |j| options[j] = g[j];
        g[k] = mex(options[0..k]);
        try testing.expectEqual(@as(u64, k), g[k]);
    }
}

// #region cross
test "the Grundy sum agrees with searching the combined game tree" {
    const allowed = [_]u64{ 1, 3, 4 };
    var g: [16]u64 = undefined;
    subtractionGrundy(&allowed, &g);

    var rng = std.Random.DefaultPrng.init(1717);
    const r = rng.random();
    var reference: Reference = .{ .allowed = &allowed };

    for (0..2000) |_| {
        const count = r.intRangeAtMost(usize, 1, 3);
        var piles: [3]usize = undefined;
        var numbers: [3]u64 = undefined;
        for (0..count) |i| {
            piles[i] = r.intRangeAtMost(usize, 0, Reference.max_pile);
            numbers[i] = g[piles[i]];
        }

        try testing.expectEqual(reference.wins(piles[0..count]), sumWins(numbers[0..count]));
    }
}

/// The reference answer: the definition over the whole combined game, with each position remembered.
///
/// The recursion never mentions Grundy numbers or exclusive-or - it is "winning if some move leads to a losing
/// position" over the combined game, which is the thing the theorem is a claim about. Memoising only stops it
/// re-deriving the same position through every order of play.
const Reference = struct {
    const max_pile = 12;
    const stride = max_pile + 1;

    memo: [stride * stride * stride]u8 = @splat(0),
    allowed: []const u64,

    fn key(piles: []const usize) usize {
        var k: usize = 0;
        for (0..3) |i| {
            k = k * stride + if (i < piles.len) piles[i] else 0;
        }
        return k;
    }

    fn wins(self: *Reference, piles: []usize) bool {
        const k = key(piles);
        if (self.memo[k] != 0) return self.memo[k] == 1;

        var result = false;
        outer: for (piles, 0..) |p, i| {
            for (self.allowed) |a| {
                if (a <= p) {
                    piles[i] = p - @as(usize, @intCast(a));
                    const opponent_wins = self.wins(piles);
                    piles[i] = p;
                    if (!opponent_wins) {
                        result = true;
                        break :outer;
                    }
                }
            }
        }

        self.memo[k] = if (result) 1 else 2;
        return result;
    }
};

test "Grundy's game: the numbers agree with searching the real multiset game" {
    var g: [24]u64 = undefined;
    grundysGame(&g);

    var rng = std.Random.DefaultPrng.init(1818);
    const r = rng.random();

    // Smaller than the other cross-check on purpose: the multiset search cannot be memoised by a fixed-size
    // table, since splitting grows the pile list, so it pays the full exponential cost of every order of play.
    for (0..200) |_| {
        const count = r.intRangeAtMost(usize, 1, 2);
        var piles: [4]usize = undefined;
        var numbers: [4]u64 = undefined;
        for (0..count) |i| {
            piles[i] = r.intRangeAtMost(usize, 0, 9);
            numbers[i] = g[piles[i]];
        }

        var buffer: [16]usize = undefined;
        @memcpy(buffer[0..count], piles[0..count]);
        try testing.expectEqual(searchSplit(buffer[0..count], &buffer, count), sumWins(numbers[0..count]));
    }
}

/// Grundy's game by definition: try every split of every pile.
fn searchSplit(piles: []usize, storage: []usize, count: usize) bool {
    for (0..count) |i| {
        const n = piles[i];
        var a: usize = 1;
        while (a * 2 < n) : (a += 1) {
            // Replace pile i with a, and append n-a.
            storage[i] = a;
            storage[count] = n - a;
            const opponent_wins = searchSplit(storage[0 .. count + 1], storage, count + 1);
            storage[i] = n;
            if (!opponent_wins) return true;
        }
        piles[i] = n;
    }
    return false;
}
// #endregion cross
