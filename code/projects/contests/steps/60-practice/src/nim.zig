//! Nim, and the exclusive-or that solves it.
//!
//! Two players alternate. On each turn a player removes any positive number of stones from exactly one pile.
//! Whoever takes the last stone wins. Both play perfectly.
//!
//! The answer is one line: the first player wins exactly when the exclusive-or of the pile sizes is non-zero.
//! That is not obvious, and the whole value of this step is the proof, which is two claims about what a move
//! can and cannot do.

const std = @import("std");

// #region xor
/// The nim-sum: the exclusive-or of every pile size.
///
/// Why it works, in two claims.
///
/// **From a position with nim-sum zero, every move leaves a non-zero nim-sum.** A move changes exactly one
/// pile, from `a` to `b` with `b != a`. The new nim-sum is `0 xor a xor b = a xor b`, which is non-zero
/// precisely because `b != a`. So the player to move from a zero position hands a non-zero one back, always.
///
/// **From a position with nim-sum `s != 0`, some move leaves zero.** Let `h` be the highest set bit of `s`.
/// Some pile has that bit set - the bit got into the nim-sum from somewhere. Call it `a`, and let
/// `b = a xor s`. Since `a` and `s` share the bit at `h`, the exclusive-or clears it, so `b < a` and the move
/// from `a` to `b` is legal. The new nim-sum is `s xor a xor b = s xor a xor a xor s = 0`.
///
/// Together: a player facing non-zero can always move to zero, and a player facing zero must leave non-zero.
/// So from non-zero you hand your opponent zero every turn until the piles are empty, and the empty position
/// has nim-sum zero and no moves - a loss for whoever faces it. The claim follows.
pub fn nimSum(piles: []const u64) u64 {
    var s: u64 = 0;
    for (piles) |p| s ^= p;
    return s;
}

/// Is the player to move winning?
pub fn firstPlayerWins(piles: []const u64) bool {
    return nimSum(piles) != 0;
}
// #endregion xor

// #region move
/// A winning move, or null if the position is lost.
///
/// The proof above is constructive, so this function is the proof written out: find the highest set bit of
/// the nim-sum, find a pile with that bit set, and reduce it to `pile xor sum`.
pub fn winningMove(piles: []const u64) ?struct { pile: usize, take: u64 } {
    const s = nimSum(piles);
    if (s == 0) return null;

    // The highest set bit of the nim-sum. Some pile must have it set.
    const high: u6 = @intCast(63 - @clz(s));
    for (piles, 0..) |p, i| {
        if ((p >> high) & 1 == 1) {
            const target = p ^ s;
            std.debug.assert(target < p); // the proof's claim, asserted rather than assumed
            return .{ .pile = i, .take = p - target };
        }
    }
    unreachable; // the bit came from somewhere
}
// #endregion move

// #region misere
/// Misere Nim: the player who takes the LAST stone LOSES.
///
/// The same game with the result inverted, and the answer is almost the same - which is the interesting part,
/// because "almost" is doing real work.
///
/// If every pile has exactly one stone, the game is forced: the players alternate taking single stones, and
/// whoever faces an odd number of piles must take the last one. So with all piles of size 1, the first player
/// wins exactly when the number of piles is EVEN.
///
/// Otherwise - some pile has two or more - the normal rule applies unchanged: the first player wins when the
/// nim-sum is non-zero. The reason is that a player can steer the endgame: with a pile of 2 or more in hand
/// they choose whether to leave an odd or an even number of single-stone piles, so the parity question never
/// becomes binding until it is already decided.
pub fn misereFirstPlayerWins(piles: []const u64) bool {
    var all_one = true;
    for (piles) |p| {
        if (p > 1) all_one = false;
    }
    if (all_one) {
        var nonempty: usize = 0;
        for (piles) |p| {
            if (p > 0) nonempty += 1;
        }
        return nonempty % 2 == 0;
    }
    return nimSum(piles) != 0;
}
// #endregion misere

const testing = std.testing;

test "the smallest positions, by hand" {
    try testing.expect(!firstPlayerWins(&[_]u64{})); // nothing to take: the player to move has lost
    try testing.expect(!firstPlayerWins(&[_]u64{ 1, 1 })); // whatever you take, the other takes the last
    try testing.expect(firstPlayerWins(&[_]u64{ 1, 2 })); // take 1 from the two, leaving 1 and 1
    try testing.expect(!firstPlayerWins(&[_]u64{ 1, 2, 3 })); // 1 xor 2 xor 3 = 0
    try testing.expect(firstPlayerWins(&[_]u64{5})); // take all of it
}

// #region prooftest
test "the two claims of the proof, checked directly" {
    var rng = std.Random.DefaultPrng.init(1313);
    const r = rng.random();

    for (0..20_000) |_| {
        const n = r.intRangeAtMost(usize, 1, 6);
        var piles: [6]u64 = undefined;
        for (piles[0..n]) |*p| p.* = r.intRangeAtMost(u64, 0, 30);

        const s = nimSum(piles[0..n]);

        if (s == 0) {
            // Claim 1: every move from a zero position leaves non-zero.
            for (0..n) |i| {
                var take: u64 = 1;
                while (take <= piles[i]) : (take += 1) {
                    var after: [6]u64 = undefined;
                    @memcpy(after[0..n], piles[0..n]);
                    after[i] -= take;
                    try testing.expect(nimSum(after[0..n]) != 0);
                }
            }
        } else {
            // Claim 2: some move leaves zero, and winningMove finds it.
            const move = winningMove(piles[0..n]).?;
            var after: [6]u64 = undefined;
            @memcpy(after[0..n], piles[0..n]);
            after[move.pile] -= move.take;
            try testing.expectEqual(@as(u64, 0), nimSum(after[0..n]));
        }
    }
}
// #endregion prooftest

// #region cross
/// The reference answer: the definition, applied directly, with each position's verdict remembered.
///
/// Memoising is not a shortcut that borrows from the formula - the recursion is still "winning if some move
/// leads to a losing position", with no mention of exclusive-or. It only stops the search re-deriving the same
/// position through every order of play, which is what made the unmemoised version in the program give up at
/// twenty-one stones.
const Reference = struct {
    const max_pile = 7;
    const stride = max_pile + 1;

    /// 0 unknown, 1 winning, 2 losing. Big enough for four piles of seven.
    memo: [stride * stride * stride * stride]u8 = @splat(0),
    misere: bool,

    fn key(piles: []const u64) usize {
        var k: usize = 0;
        for (0..4) |i| {
            const v: usize = if (i < piles.len) @intCast(piles[i]) else 0;
            k = k * stride + v;
        }
        return k;
    }

    fn wins(self: *Reference, piles: []u64) bool {
        const k = key(piles);
        if (self.memo[k] != 0) return self.memo[k] == 1;

        var any_move = false;
        var result = false;
        outer: for (piles, 0..) |p, i| {
            var take: u64 = 1;
            while (take <= p) : (take += 1) {
                any_move = true;
                piles[i] -= take;
                const opponent_wins = self.wins(piles);
                piles[i] += take;
                if (!opponent_wins) {
                    result = true;
                    break :outer;
                }
            }
        }
        // No move means the previous player took the last stone. Normally they won, so this player has lost;
        // in misere they lost, so this player has won. That one line is the whole difference between the games.
        if (!any_move) result = self.misere;

        self.memo[k] = if (result) 1 else 2;
        return result;
    }
};

test "the xor rule agrees with searching the whole game tree" {
    var rng = std.Random.DefaultPrng.init(1414);
    const r = rng.random();
    var reference: Reference = .{ .misere = false };

    for (0..3000) |_| {
        const n = r.intRangeAtMost(usize, 1, 4);
        var piles: [4]u64 = undefined;
        for (piles[0..n]) |*p| p.* = r.intRangeAtMost(u64, 0, Reference.max_pile);

        try testing.expectEqual(reference.wins(piles[0..n]), firstPlayerWins(piles[0..n]));
    }
}

test "misere Nim agrees with searching the whole game tree" {
    var rng = std.Random.DefaultPrng.init(1515);
    const r = rng.random();
    var reference: Reference = .{ .misere = true };

    for (0..3000) |_| {
        const n = r.intRangeAtMost(usize, 1, 4);
        var piles: [4]u64 = undefined;
        for (piles[0..n]) |*p| p.* = r.intRangeAtMost(u64, 0, Reference.max_pile);

        try testing.expectEqual(reference.wins(piles[0..n]), misereFirstPlayerWins(piles[0..n]));
    }
}
// #endregion cross

test "misere differs from normal Nim exactly where the proof says it does" {
    // All piles of one: the parity rule, which is the opposite of the normal answer.
    try testing.expect(!firstPlayerWins(&[_]u64{ 1, 1 }));
    try testing.expect(misereFirstPlayerWins(&[_]u64{ 1, 1 }));
    try testing.expect(firstPlayerWins(&[_]u64{ 1, 1, 1 }));
    try testing.expect(!misereFirstPlayerWins(&[_]u64{ 1, 1, 1 }));

    // With a pile of 2 or more, the two rules agree.
    try testing.expectEqual(firstPlayerWins(&[_]u64{ 1, 1, 2 }), misereFirstPlayerWins(&[_]u64{ 1, 1, 2 }));
    try testing.expectEqual(firstPlayerWins(&[_]u64{ 3, 5, 7 }), misereFirstPlayerWins(&[_]u64{ 3, 5, 7 }));
}
