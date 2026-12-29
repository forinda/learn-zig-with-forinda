//! Grid problems: the family where the recurrence is easiest to see and the memory is easiest to waste.
//!
//! A grid, a move set - usually right and down - and a question about the routes from one corner to the other.
//! The recurrence writes itself, because a cell can only be entered from the cells its moves come from.
//!
//! What this family is really for is the habit of asking what the table costs before filling it. A grid table is
//! `rows * cols` cells, and when each row only reads the row above, almost all of them are dead the moment they
//! are written.

const std = @import("std");

// #region count
/// How many routes from the top-left to the bottom-right, moving only right or down, avoiding blocked cells.
///
///     routes(r, c) = 0                                   when (r, c) is blocked
///     routes(0, 0) = 1
///     routes(r, c) = routes(r - 1, c) + routes(r, c - 1)  otherwise, with out-of-grid counting 0
///
/// The loop keeps **one row**. `row[c]` holds the row above until the moment it is overwritten, at which point
/// it holds this row - so `row[c] + row[c - 1]` is exactly "from above, plus from the left". No second array,
/// no copying, and the order of the two reads is what makes it work.
///
/// The count is **modulo 2^64**: a route count passes `u64` at about ninety cells of path, so a grid worth
/// calling big overflows every time. Wrapping is the honest statement of what the function returns, and it is
/// why these problems are nearly always posed modulo a prime instead - stage 7.
pub fn countRoutes(rows: usize, cols: usize, blocked: []const bool, row: []u64) u64 {
    std.debug.assert(blocked.len == rows * cols and row.len == cols);
    @memset(row, 0);

    for (0..rows) |r| {
        for (0..cols) |c| {
            if (blocked[r * cols + c]) {
                row[c] = 0;
            } else if (r == 0 and c == 0) {
                row[c] = 1;
            } else if (c > 0) {
                row[c] +%= row[c - 1]; // row[c] is still the cell above; wrapping, see above
            }
            // c == 0 and r > 0: row[0] already holds the cell above, which is what it should be
        }
    }
    return row[cols - 1];
}
// #endregion count

// #region cheapest
/// The cheapest route, by the same shape, with `min` where the counting had `+`.
///
///     cheapest(r, c) = cost(r, c) + min(cheapest(r - 1, c), cheapest(r, c - 1))
///
/// One operator's difference. Recognising that two problems share a recurrence and differ only in the operator
/// is most of what "which family is this?" means.
pub fn cheapestRoute(rows: usize, cols: usize, cost: []const u64, row: []u64) u64 {
    std.debug.assert(cost.len == rows * cols and row.len == cols);

    for (0..rows) |r| {
        for (0..cols) |c| {
            const here = cost[r * cols + c];
            if (r == 0 and c == 0) {
                row[c] = here;
            } else if (r == 0) {
                row[c] = row[c - 1] + here;
            } else if (c == 0) {
                row[c] = row[c] + here;
            } else {
                row[c] = @min(row[c], row[c - 1]) + here;
            }
        }
    }
    return row[cols - 1];
}
// #endregion cheapest

const testing = std.testing;

/// The recurrence, directly, for the tests to check the loop against.
fn routesSpec(rows: usize, cols: usize, blocked: []const bool, r: isize, c: isize) u64 {
    if (r < 0 or c < 0) return 0;
    const ru: usize = @intCast(r);
    const cu: usize = @intCast(c);
    if (ru >= rows or cu >= cols) return 0;
    if (blocked[ru * cols + cu]) return 0;
    if (r == 0 and c == 0) return 1;
    return routesSpec(rows, cols, blocked, r - 1, c) + routesSpec(rows, cols, blocked, r, c - 1);
}

fn cheapestSpec(rows: usize, cols: usize, cost: []const u64, r: isize, c: isize) u64 {
    const big = std.math.maxInt(u64) / 4;
    if (r < 0 or c < 0) return big;
    const ru: usize = @intCast(r);
    const cu: usize = @intCast(c);
    if (r == 0 and c == 0) return cost[0];
    const from_above = cheapestSpec(rows, cols, cost, r - 1, c);
    const from_left = cheapestSpec(rows, cols, cost, r, c - 1);
    return @min(from_above, from_left) + cost[ru * cols + cu];
}

test "a 3x3 grid with no obstacles has six routes" {
    var blocked = std.mem.zeroes([9]bool);
    var row: [3]u64 = undefined;
    try testing.expectEqual(@as(u64, 6), countRoutes(3, 3, &blocked, &row));
}

// #region blockedtest
test "one blocked cell in the middle leaves two" {
    var blocked = std.mem.zeroes([9]bool);
    blocked[4] = true; // the centre
    var row: [3]u64 = undefined;
    try testing.expectEqual(@as(u64, 2), countRoutes(3, 3, &blocked, &row));
}

test "a blocked start or finish means no routes at all" {
    var blocked = std.mem.zeroes([9]bool);
    var row: [3]u64 = undefined;
    blocked[0] = true;
    try testing.expectEqual(@as(u64, 0), countRoutes(3, 3, &blocked, &row));
    blocked[0] = false;
    blocked[8] = true;
    try testing.expectEqual(@as(u64, 0), countRoutes(3, 3, &blocked, &row));
}
// #endregion blockedtest

test "a single cell, and a single row" {
    var blocked = std.mem.zeroes([4]bool);
    var row: [4]u64 = undefined;
    try testing.expectEqual(@as(u64, 1), countRoutes(1, 1, blocked[0..1], row[0..1]));
    try testing.expectEqual(@as(u64, 1), countRoutes(1, 4, &blocked, &row));
}

// #region cross
test "the one-row loop agrees with the recurrence on random grids" {
    var rng = std.Random.DefaultPrng.init(777);
    const r = rng.random();

    for (0..500) |_| {
        const rows = r.intRangeAtMost(usize, 1, 6);
        const cols = r.intRangeAtMost(usize, 1, 6);
        var blocked: [36]bool = undefined;
        for (blocked[0 .. rows * cols]) |*b| b.* = r.uintLessThan(u8, 100) < 20;

        var row: [6]u64 = undefined;
        const got = countRoutes(rows, cols, blocked[0 .. rows * cols], row[0..cols]);
        const spec = routesSpec(rows, cols, blocked[0 .. rows * cols], @intCast(rows - 1), @intCast(cols - 1));
        try testing.expectEqual(spec, got);
    }
}

test "the cheapest route agrees with its recurrence too" {
    var rng = std.Random.DefaultPrng.init(888);
    const r = rng.random();

    for (0..500) |_| {
        const rows = r.intRangeAtMost(usize, 1, 6);
        const cols = r.intRangeAtMost(usize, 1, 6);
        var cost: [36]u64 = undefined;
        for (cost[0 .. rows * cols]) |*x| x.* = r.intRangeAtMost(u64, 0, 50);

        var row: [6]u64 = undefined;
        const got = cheapestRoute(rows, cols, cost[0 .. rows * cols], row[0..cols]);
        const spec = cheapestSpec(rows, cols, cost[0 .. rows * cols], @intCast(rows - 1), @intCast(cols - 1));
        try testing.expectEqual(spec, got);
    }
}
// #endregion cross
