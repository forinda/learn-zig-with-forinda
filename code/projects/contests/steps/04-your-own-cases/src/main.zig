//! contests: the algorithms a contest assumes. Step 4: finding your own bug before the judge does.

const std = @import("std");
const solve = @import("solve.zig");

/// The largest case a stress test should generate. Small on purpose: a bug that exists at all almost always shows
/// up in a tiny case, and a tiny case is one you can read.
const max_len = 8;

// #region stress
/// Run both solutions on random small cases until they disagree. Returns the first case that broke, or null.
///
/// Small values as well as a small length: -3..3 makes ties, zeroes and all-negative runs common, and those are
/// where the mistakes live. Drawing from -1000..1000 would hide this bug for a very long time.
fn findDisagreement(
    comptime suspect: fn ([]const i64) i64,
    seed: u64,
    tries: usize,
    case: *[max_len]i64,
) ?usize {
    var rng = std.Random.DefaultPrng.init(seed);
    const r = rng.random();
    for (0..tries) |_| {
        const len = r.intRangeAtMost(usize, 1, max_len);
        for (case[0..len]) |*x| x.* = r.intRangeAtMost(i64, -3, 3);
        if (solve.brute(case[0..len]) != suspect(case[0..len])) return len;
    }
    return null;
}
// #endregion stress

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var case: [max_len]i64 = undefined;

    try out.writeAll("stress testing the version that looks right:\n");
    if (findDisagreement(solve.buggy, 1, 100_000, &case)) |len| {
        try out.print("  disagreed on {any}\n", .{case[0..len]});
        try out.print("  brute force says {d}, the fast one says {d}\n", .{
            solve.brute(case[0..len]),
            solve.buggy(case[0..len]),
        });
        try out.writeAll("  every number is negative, so the best run is the least bad single number.\n");
        try out.writeAll("  starting the running total at 0 allows the empty run, which the problem does not.\n");
    } else {
        try out.writeAll("  no disagreement found - which would mean the stress test is not looking hard enough\n");
    }

    try out.writeAll("\nstress testing the corrected version:\n");
    if (findDisagreement(solve.fast, 1, 100_000, &case)) |len| {
        try out.print("  disagreed on {any}\n", .{case[0..len]});
    } else {
        try out.writeAll("  100000 random cases, no disagreement\n");
    }

    try out.writeAll("\nThis is not a proof. It is a cheap, repeatable way to be wrong less often.\n");
}

test "the stress test finds the bug, and does not invent one in the correct version" {
    var case: [max_len]i64 = undefined;
    // Any seed should do: the bug needs only an all-negative case, which is common at these values.
    for ([_]u64{ 1, 2, 3, 99 }) |seed| {
        try std.testing.expect(findDisagreement(solve.buggy, seed, 100_000, &case) != null);
        try std.testing.expectEqual(@as(?usize, null), findDisagreement(solve.fast, seed, 20_000, &case));
    }
}

test "the case the stress test reports really is a disagreement" {
    var case: [max_len]i64 = undefined;
    const len = findDisagreement(solve.buggy, 1, 100_000, &case).?;
    try std.testing.expect(solve.brute(case[0..len]) != solve.buggy(case[0..len]));
}
