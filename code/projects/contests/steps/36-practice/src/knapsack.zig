//! Dynamic programming, as a method rather than a list of problems.
//!
//! Every problem in this stage is written the same way round: **a recurrence first, a loop second**. The
//! recurrence says what the answer to a subproblem is in terms of smaller ones. The loop is a bookkeeping
//! detail - fill the table in an order where everything a cell needs is already there.
//!
//! Writing the loop first is how people get stuck, because the loop is the part that does not explain itself.
//!
//! The warm-up is the knapsack. A bag that holds `room` units of weight, items with a weight and a value, and
//! the question of the most value that fits.

const std = @import("std");

pub const Item = struct { weight: u32, value: u64 };

// #region recurrence
/// The recurrence, written directly as a recursion so the two can be compared.
///
///     best(i, left) = the most value from items i.. in a bag with `left` room
///
///     best(n, left)  = 0                                    no items left
///     best(i, left)  = best(i + 1, left)                    when item i does not fit
///     best(i, left)  = max(                                 otherwise, the only two choices:
///         best(i + 1, left),                                  leave it
///         best(i + 1, left - w[i]) + v[i])                    take it
///
/// This is correct and exponential: it asks the same question over and over. What makes it a dynamic
/// programming problem is that there are only `n * (room + 1)` distinct questions, so the repeats are the
/// entire cost.
pub fn slow(items: []const Item, i: usize, left: u32) u64 {
    if (i == items.len) return 0;
    const without = slow(items, i + 1, left);
    if (items[i].weight > left) return without;
    const with = slow(items, i + 1, left - items[i].weight) + items[i].value;
    return @max(without, with);
}
// #endregion recurrence

// #region loop
/// The same recurrence as a loop, over one row instead of a table.
///
/// `best[r]` is the most value that fits in `r` room, using the items considered so far. Each item is folded in
/// by reading the row as it was *before* that item - which is what the **downwards** sweep over `r` achieves.
/// Upwards, `best[r - w]` would already include this item, and the item would be usable more than once.
///
/// That one detail is the difference between this problem and the next one, and it is a loop detail, not a
/// recurrence detail: the recurrence never mentions the direction.
pub fn best(items: []const Item, room: u32, row: []u64) u64 {
    std.debug.assert(row.len == room + 1);
    @memset(row, 0);

    for (items) |item| {
        if (item.weight > room) continue;
        var r: u32 = room;
        while (r >= item.weight) : (r -= 1) {
            row[r] = @max(row[r], row[r - item.weight] + item.value);
        }
    }
    return row[room];
}

/// The same loop with the sweep the other way, which answers a different question: each item may be taken any
/// number of times. One line's difference, and it is worth being able to say which line.
pub fn bestRepeating(items: []const Item, room: u32, row: []u64) u64 {
    std.debug.assert(row.len == room + 1);
    @memset(row, 0);

    for (items) |item| {
        if (item.weight > room) continue;
        var r: u32 = item.weight;
        while (r <= room) : (r += 1) {
            row[r] = @max(row[r], row[r - item.weight] + item.value);
        }
    }
    return row[room];
}
// #endregion loop

const testing = std.testing;

test "a worked example, by hand" {
    // Room 10. Items (5, 10), (4, 40), (6, 30), (3, 50).
    // The best is (4, 40) + (3, 50) = 90 in 7 units; adding anything else overflows.
    const items = [_]Item{
        .{ .weight = 5, .value = 10 },
        .{ .weight = 4, .value = 40 },
        .{ .weight = 6, .value = 30 },
        .{ .weight = 3, .value = 50 },
    };
    var row: [11]u64 = undefined;
    try testing.expectEqual(@as(u64, 90), best(&items, 10, &row));
}

test "an item heavier than the bag is simply ignored" {
    const items = [_]Item{.{ .weight = 50, .value = 1000 }};
    var row: [11]u64 = undefined;
    try testing.expectEqual(@as(u64, 0), best(&items, 10, &row));
}

test "no items, or no room, is zero" {
    var row: [11]u64 = undefined;
    try testing.expectEqual(@as(u64, 0), best(&[_]Item{}, 10, &row));
    var tiny: [1]u64 = undefined;
    const items = [_]Item{.{ .weight = 1, .value = 5 }};
    try testing.expectEqual(@as(u64, 0), best(&items, 0, &tiny));
}

// #region direction
test "the sweep direction is the difference between taking an item once and any number of times" {
    // One item of weight 3 and value 10, in a bag of 10. Once: 10. Repeating: three of them, 30.
    const items = [_]Item{.{ .weight = 3, .value = 10 }};
    var row: [11]u64 = undefined;
    try testing.expectEqual(@as(u64, 10), best(&items, 10, &row));
    try testing.expectEqual(@as(u64, 30), bestRepeating(&items, 10, &row));
}
// #endregion direction

// #region cross
test "the loop agrees with the recurrence it came from" {
    // The strongest check available: the slow recursion *is* the specification, so this compares the
    // implementation against the definition rather than against a second implementation of the same idea.
    var rng = std.Random.DefaultPrng.init(808);
    const r = rng.random();

    for (0..300) |_| {
        var items: [10]Item = undefined;
        const n = r.intRangeAtMost(usize, 0, 10);
        for (items[0..n]) |*item| item.* = .{
            .weight = r.intRangeAtMost(u32, 1, 12),
            .value = r.intRangeAtMost(u64, 1, 100),
        };
        const room = r.intRangeAtMost(u32, 0, 20);

        var row: [21]u64 = undefined;
        const fast = best(items[0..n], room, row[0 .. room + 1]);
        const spec = slow(items[0..n], 0, room);
        try testing.expectEqual(spec, fast);
    }
}

test "the repeating version agrees with its own recurrence" {
    var rng = std.Random.DefaultPrng.init(909);
    const r = rng.random();

    for (0..300) |_| {
        var items: [6]Item = undefined;
        const n = r.intRangeAtMost(usize, 0, 6);
        for (items[0..n]) |*item| item.* = .{
            .weight = r.intRangeAtMost(u32, 1, 8),
            .value = r.intRangeAtMost(u64, 1, 50),
        };
        const room = r.intRangeAtMost(u32, 0, 16);

        var row: [17]u64 = undefined;
        const fast = bestRepeating(items[0..n], room, row[0 .. room + 1]);
        try testing.expectEqual(slowRepeating(items[0..n], room), fast);
    }
}

/// The repeating recurrence: best(left) = max over items that fit of best(left - w) + v.
fn slowRepeating(items: []const Item, left: u32) u64 {
    var top: u64 = 0;
    for (items) |item| {
        if (item.weight > left) continue;
        top = @max(top, slowRepeating(items, left - item.weight) + item.value);
    }
    return top;
}
// #endregion cross
