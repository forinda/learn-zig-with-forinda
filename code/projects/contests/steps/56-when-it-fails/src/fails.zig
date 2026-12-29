//! Where greedy quietly stops working.
//!
//! The previous step proved a greedy choice correct. This one is about the problems where no such proof exists,
//! and - more useful - about how to tell the difference before you have written anything.
//!
//! The honest test is not "does it pass my examples". It is "can I write the swap?" If you cannot write down the
//! exchange that makes an optimal answer agree with the greedy choice, there is probably no such exchange, and
//! the reason is usually visible in the problem: the greedy choice changes what the remaining problem *is*.

const std = @import("std");

// #region coins
/// The fewest coins making `amount`, taking the largest coin that fits at each step.
///
/// Correct for some coin systems and not others, and nothing about the algorithm says which. For {1, 5, 10, 25}
/// it is right for every amount; for {1, 3, 4} it is wrong at 6.
///
/// Why the exchange argument fails: taking the largest coin changes which coins remain useful. There is no swap
/// that fixes a greedy choice locally, because the mistake only shows up in how the rest divides.
pub fn greedyCoins(coins: []const u32, amount: u32) ?u32 {
    // `coins` must be sorted ascending.
    var left = amount;
    var used: u32 = 0;
    var i = coins.len;
    while (i > 0 and left > 0) {
        i -= 1;
        while (coins[i] <= left) {
            left -= coins[i];
            used += 1;
        }
    }
    return if (left == 0) used else null;
}

/// The right answer, by the loop from stage 6.
pub fn fewestCoins(coins: []const u32, amount: u32, table: []u32) ?u32 {
    std.debug.assert(table.len >= amount + 1);
    const none = std.math.maxInt(u32);
    @memset(table[0 .. amount + 1], none);
    table[0] = 0;
    for (1..amount + 1) |a| {
        for (coins) |c| {
            if (c <= a and table[a - c] != none) {
                table[a] = @min(table[a], table[a - c] + 1);
            }
        }
    }
    return if (table[amount] == none) null else table[amount];
}

/// Is a coin system canonical - that is, is the greedy algorithm right for every amount up to `limit`?
///
/// There is a theorem saying it is enough to check amounts below a bound derived from the coins, but checking a
/// generous range directly is both simpler and enough for the sizes a problem gives, and it does not require
/// trusting a bound you have not verified.
pub fn isCanonical(coins: []const u32, limit: u32, table: []u32) bool {
    for (1..limit + 1) |a| {
        const g = greedyCoins(coins, @intCast(a));
        const best = fewestCoins(coins, @intCast(a), table);
        if (g == null and best == null) continue;
        if (g == null or best == null) return false;
        if (g.? != best.?) return false;
    }
    return true;
}
// #endregion coins

// #region knapsack
/// Fill a knapsack by taking the best value-per-weight first.
///
/// This is exactly right when items can be cut into pieces, and the exchange argument works: swap any fraction
/// of a worse-ratio item for the same weight of a better-ratio one. When items are whole, that swap is not
/// available, and the algorithm is wrong.
///
/// The failure is instructive: the greedy answer can be arbitrarily bad, not just slightly off. The program
/// measures how bad.
pub fn greedyKnapsack(weights: []const u64, values: []const u64, room: u64, order: []usize) u64 {
    for (order, 0..) |*o, i| o.* = i;
    const Ctx = struct {
        w: []const u64,
        v: []const u64,
        fn better(ctx: @This(), a: usize, b: usize) bool {
            // value[a]/weight[a] > value[b]/weight[b], cross-multiplied.
            return ctx.v[a] * ctx.w[b] > ctx.v[b] * ctx.w[a];
        }
    };
    std.mem.sort(usize, order, Ctx{ .w = weights, .v = values }, Ctx.better);

    var left = room;
    var total: u64 = 0;
    for (order) |i| {
        if (weights[i] <= left) {
            left -= weights[i];
            total += values[i];
        }
    }
    return total;
}

/// The right answer, from stage 6.
pub fn bestKnapsack(weights: []const u64, values: []const u64, room: u64, table: []u64) u64 {
    std.debug.assert(table.len >= room + 1);
    @memset(table[0 .. room + 1], 0);
    for (weights, values) |w, v| {
        if (w > room) continue;
        var r = room;
        while (r >= w) : (r -= 1) {
            table[r] = @max(table[r], table[r - w] + v);
            if (r == w) break;
        }
    }
    return table[room];
}
// #endregion knapsack

const testing = std.testing;

// #region canonical
test "which coin systems the greedy algorithm is right for" {
    var table: [200]u32 = undefined;

    // The everyday one, and the reason the idea feels obviously right.
    try testing.expect(isCanonical(&[_]u32{ 1, 5, 10, 25 }, 150, &table));
    // Powers of two.
    try testing.expect(isCanonical(&[_]u32{ 1, 2, 4, 8, 16 }, 150, &table));
    // And one that is not, failing first at 6: greedy takes 4 + 1 + 1, while 3 + 3 is two coins.
    try testing.expect(!isCanonical(&[_]u32{ 1, 3, 4 }, 150, &table));
    try testing.expectEqual(@as(?u32, 3), greedyCoins(&[_]u32{ 1, 3, 4 }, 6));
    try testing.expectEqual(@as(?u32, 2), fewestCoins(&[_]u32{ 1, 3, 4 }, 6, &table));
}

test "greedy coins can also fail to find any answer where one exists" {
    var table: [200]u32 = undefined;
    // With coins 3 and 5, the amount 6 is 3 + 3. Greedy takes 5 and is then stuck with 1 left over.
    try testing.expectEqual(@as(?u32, null), greedyCoins(&[_]u32{ 3, 5 }, 6));
    try testing.expectEqual(@as(?u32, 2), fewestCoins(&[_]u32{ 3, 5 }, 6, &table));
}
// #endregion canonical

test "the fractional knapsack's greedy order is right; the whole-item one is not" {
    var order: [3]usize = undefined;
    var table: [20]u64 = undefined;
    const weights = [_]u64{ 10, 6, 6 };
    const values = [_]u64{ 20, 11, 11 };
    // Ratios: 2.0, 1.83, 1.83. Greedy takes the first and then has 2 room left over: 20.
    try testing.expectEqual(@as(u64, 20), greedyKnapsack(&weights, &values, 12, &order));
    // The right answer takes the two sixes: 22.
    try testing.expectEqual(@as(u64, 22), bestKnapsack(&weights, &values, 12, &table));
}

// #region cross
test "how often the greedy knapsack is wrong, and by how much" {
    var rng = std.Random.DefaultPrng.init(6060);
    const r = rng.random();

    var wrong: usize = 0;
    var worst_ratio: f64 = 1;
    const rounds = 4000;

    for (0..rounds) |_| {
        const n = r.intRangeAtMost(usize, 1, 8);
        var weights: [8]u64 = undefined;
        var values: [8]u64 = undefined;
        for (0..n) |i| {
            weights[i] = r.intRangeAtMost(u64, 1, 20);
            values[i] = r.intRangeAtMost(u64, 1, 40);
        }
        const room = r.intRangeAtMost(u64, 1, 40);

        var order: [8]usize = undefined;
        var table: [41]u64 = undefined;
        const greedy = greedyKnapsack(weights[0..n], values[0..n], room, order[0..n]);
        const best = bestKnapsack(weights[0..n], values[0..n], room, &table);

        try testing.expect(greedy <= best); // greedy can never beat the optimum
        if (greedy < best) {
            wrong += 1;
            if (greedy > 0) {
                worst_ratio = @max(worst_ratio, @as(f64, @floatFromInt(best)) / @as(f64, @floatFromInt(greedy)));
            }
        }
    }

    // Wrong often enough that the test can assert it rather than hope for it.
    try testing.expect(wrong > rounds / 10);
}

test "greedy coins never beat the loop, and the loop never fails where greedy succeeds" {
    var rng = std.Random.DefaultPrng.init(7070);
    const r = rng.random();
    var table: [120]u32 = undefined;

    for (0..3000) |_| {
        const n = r.intRangeAtMost(usize, 1, 4);
        var coins: [4]u32 = undefined;
        for (0..n) |i| coins[i] = r.intRangeAtMost(u32, 1, 25);
        std.mem.sort(u32, coins[0..n], {}, std.sort.asc(u32));
        const amount = r.intRangeAtMost(u32, 0, 100);

        const g = greedyCoins(coins[0..n], amount);
        const best = fewestCoins(coins[0..n], amount, &table);

        // Two separate claims. Greedy never uses fewer coins than the optimum, and greedy finding any answer
        // means one exists - but greedy failing proves nothing, which is exactly the bug.
        if (g) |gv| {
            try testing.expect(best != null);
            try testing.expect(gv >= best.?);
        }
    }
}
// #endregion cross
