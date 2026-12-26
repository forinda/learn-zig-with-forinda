//! Data in three parts, a model that only remembers, and taking turns.

const std = @import("std");
const sample = @import("sample.zig");

// #region split
/// The numbers of the rows that are for learning, for choosing between models, and for the final result.
pub const Parts = struct { learn: []const usize, choose: []const usize, report: []const usize };

/// Shuffles the numbers 0, 1, 2 and so on, and deals them out: 60% to learn, 20% to choose, and the rest to report.
pub fn split(random: std.Random, order: []usize) Parts {
    for (order, 0..) |*row, i| row.* = i;
    // Fisher and Yates: from the back, swap each one with any of those that are left.
    var left = order.len;
    while (left > 1) : (left -= 1) std.mem.swap(usize, &order[left - 1], &order[random.uintLessThan(usize, left)]);

    const a = order.len * 6 / 10;
    const b = order.len * 8 / 10;
    return .{ .learn = order[0..a], .choose = order[a..b], .report = order[b..] };
}
// #endregion split

// #region near
pub const Row = struct { x: [2]f64, yes: bool };

/// Nearest neighbours: which share of the `k` rows closest to this place are a yes? It learns nothing, it only looks things up.
pub fn near(rows: []const Row, chosen: []const usize, k: usize, x: [2]f64) f64 {
    var best: [256]struct { away: f64, yes: bool } = undefined; // the closest so far, in order
    var count: usize = 0;
    for (chosen) |i| {
        const across = rows[i].x[0] - x[0];
        const up = rows[i].x[1] - x[1];
        const away = across * across + up * up; // the root wouldn't change the order
        if (count == k and away >= best[k - 1].away) continue;
        if (count < k) count += 1;
        var at = count - 1;
        while (at > 0 and best[at - 1].away > away) : (at -= 1) best[at] = best[at - 1];
        best[at] = .{ .away = away, .yes = rows[i].yes };
    }
    var yes: f64 = 0;
    for (best[0..count]) |one| yes += if (one.yes) 1 else 0;
    return yes / @as(f64, @floatFromInt(count));
}

/// The share of right answers for some rows, by looking them up among others.
pub fn right(rows: []const Row, chosen: []const usize, k: usize, asked: []const usize) f64 {
    var count: f64 = 0;
    for (asked) |i| {
        if ((near(rows, chosen, k, rows[i].x) > 0.5) == rows[i].yes) count += 1;
    }
    return count / @as(f64, @floatFromInt(asked.len));
}
// #endregion near

// #region turns
/// Cross-validation: cuts the rows into equal pieces, and each piece is asked once, while all others are there to learn from.
/// Writes one result for each piece.
pub fn turns(rows: []const Row, order: []const usize, k: usize, results: []f64) void {
    var others: [1024]usize = undefined;
    for (results, 0..) |*result, piece| {
        const from = order.len * piece / results.len;
        const to = order.len * (piece + 1) / results.len;
        @memcpy(others[0..from], order[0..from]);
        @memcpy(others[from..][0 .. order.len - to], order[to..]);
        result.* = right(rows, others[0 .. order.len - (to - from)], k, order[from..to]);
    }
}
// #endregion turns

// #region moons
/// Made-up rows: two half circles that reach into each other, and chance. First all that are a yes, and then all the others.
pub fn moons(random: std.Random, rows: []Row) void {
    for (rows, 0..) |*row, i| {
        const yes = i < rows.len / 2;
        const angle = std.math.pi * sample.uniform(random);
        const x: [2]f64 = if (yes) .{ @cos(angle) - 0.5, @sin(angle) - 0.25 } else .{ 0.5 - @cos(angle), 0.25 - @sin(angle) };
        row.* = .{ .x = .{ x[0] + 0.3 * sample.normal(random), x[1] + 0.3 * sample.normal(random) }, .yes = yes };
    }
}
// #endregion moons

// #region test
test "every row is in exactly one part" {
    var prng: std.Random.DefaultPrng = .init(1);
    for ([_]usize{ 5, 60, 301 }) |count| {
        var order: [301]usize = undefined;
        const parts = split(prng.random(), order[0..count]);
        var seen: [301]u8 = @splat(0);
        for ([_][]const usize{ parts.learn, parts.choose, parts.report }) |part| for (part) |i| {
            seen[i] += 1;
        };
        for (seen[0..count]) |times| try std.testing.expectEqual(1, times);
    }
}

test "after shuffling, each part has about as many of each kind" {
    var prng: std.Random.DefaultPrng = .init(2);
    var rows: [1000]Row = undefined;
    moons(prng.random(), &rows);
    var order: [1000]usize = undefined;
    const parts = split(prng.random(), &order);
    for ([_][]const usize{ parts.learn, parts.choose, parts.report }) |part| {
        var yes: f64 = 0;
        for (part) |i| yes += if (rows[i].yes) 1 else 0;
        try std.testing.expectApproxEqAbs(@as(f64, 0.5), yes / @as(f64, @floatFromInt(part.len)), 0.12);
    }
}

test "the nearest rows decide" {
    const rows = [_]Row{
        .{ .x = .{ 0, 0 }, .yes = true },
        .{ .x = .{ 1, 0 }, .yes = false },
        .{ .x = .{ 0, 2 }, .yes = false },
        .{ .x = .{ 9, 9 }, .yes = true },
    };
    const all = [_]usize{ 0, 1, 2, 3 };
    try std.testing.expectEqual(1, near(&rows, &all, 1, .{ 0.1, 0 }));
    try std.testing.expectApproxEqAbs(1.0 / 3.0, near(&rows, &all, 3, .{ 0.1, 0 }), 1e-12);
    try std.testing.expectEqual(0.5, near(&rows, &all, 4, .{ 0.1, 0 }));
    // Asked about what it remembers, it's always right.
    try std.testing.expectEqual(1, right(&rows, &all, 1, &all));
}

test "taking turns asks every row once" {
    var prng: std.Random.DefaultPrng = .init(3);
    var rows: [103]Row = undefined;
    moons(prng.random(), &rows);
    var order: [103]usize = undefined;
    _ = split(prng.random(), &order);
    // With as many pieces as rows, it's the same as leaving out one row at a time.
    var results: [103]f64 = undefined;
    turns(&rows, &order, 5, &results);
    for (results, order) |result, i| {
        var others: [102]usize = undefined;
        var n: usize = 0;
        for (order) |other| if (other != i) {
            others[n] = other;
            n += 1;
        };
        try std.testing.expectEqual(right(&rows, &others, 5, &.{i}), result);
    }
}
// #endregion test
