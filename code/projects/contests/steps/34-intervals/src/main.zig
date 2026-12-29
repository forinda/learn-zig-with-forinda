//! contests: interval problems.

const std = @import("std");
const interval = @import("interval.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;
    var rng = std.Random.DefaultPrng.init(97531);
    const r = rng.random();

    // #region greedy
    // Greedily merging the cheapest neighbouring pair is the obvious idea, and it is wrong.
    // How wrong, measured over many random rows rather than argued from one example.
    {
        const trials = 20_000;
        var worse: u32 = 0;
        var total_gap: f64 = 0;
        var worst_gap: f64 = 0;
        var worst_row: [8]u64 = undefined;
        var worst_n: usize = 0;

        for (0..trials) |_| {
            var piles: [8]u64 = undefined;
            const n = r.intRangeAtMost(usize, 2, 8);
            for (piles[0..n]) |*p| p.* = r.intRangeAtMost(u64, 1, 50);

            var table: [64]u64 = undefined;
            var prefix: [9]u64 = undefined;
            const best = interval.cheapest(piles[0..n], table[0 .. n * n], prefix[0 .. n + 1]);
            const greedy = greedyMerge(piles[0..n]);

            if (greedy > best) {
                worse += 1;
                const gap = @as(f64, @floatFromInt(greedy - best)) / @as(f64, @floatFromInt(best)) * 100;
                total_gap += gap;
                if (gap > worst_gap) {
                    worst_gap = gap;
                    @memcpy(worst_row[0..n], piles[0..n]);
                    worst_n = n;
                }
            }
        }

        try out.print("merging the cheapest neighbouring pair, over {d} random rows of 2 to 8 piles\n", .{trials});
        try out.print("  it is worse on {d} of them ({d:.1}%)\n", .{ worse, @as(f64, @floatFromInt(worse)) / trials * 100 });
        try out.print("  average overspend when wrong {d:.1}%, worst {d:.1}%\n", .{ total_gap / @as(f64, @floatFromInt(worse)), worst_gap });
        try out.writeAll("  the worst row:");
        for (worst_row[0..worst_n]) |p| try out.print(" {d}", .{p});
        try out.writeAll("\n  Note what those numbers do and do not say. Greedy is right about five times in six,\n");
        try out.writeAll("  and when wrong it overspends by a few percent - as an approximation it is decent.\n");
        try out.writeAll("  As an answer it is useless, because a few percent off is a wrong answer, and the\n");
        try out.writeAll("  17.5% is how often you would be told so. No tie-breaking rule fixes it: the\n");
        try out.writeAll("  split has to be tried, which is what the recurrence does and greedy does not.\n\n");
    }
    // #endregion greedy

    // #region cubic
    // O(n^3) measured, which is the point of saying it before writing it.
    {
        try out.writeAll("filling an n-by-n interval table\n");
        try out.writeAll("      n        steps         time      memory\n");
        for ([_]usize{ 100, 200, 400, 800 }) |n| {
            const piles = try gpa.alloc(u64, n);
            defer gpa.free(piles);
            for (piles) |*p| p.* = r.intRangeAtMost(u64, 1, 1000);
            const table = try gpa.alloc(u64, n * n);
            defer gpa.free(table);
            const prefix = try gpa.alloc(u64, n + 1);
            defer gpa.free(prefix);

            const started = std.Io.Clock.now(.awake, init.io);
            _ = interval.cheapest(piles, table, prefix);
            const took = nanos(started, init.io);

            try out.print("  {d: >5}   {d: >10}   {d: >8.2} ms   {d: >5} KB\n", .{
                n, n * n * n / 6, took, n * n * @sizeOf(u64) / 1024,
            });
        }
        try out.writeAll("  Doubling n multiplies the time by about eight, which is what a cube does.\n");
        try out.writeAll("  At n = 5000 that would be 2*10^10 steps and 200 MB: both past a contest limit,\n");
        try out.writeAll("  and the way to know is to work it out before writing the loop, not after.\n");
    }
    // #endregion cubic
}

/// Repeatedly merge the cheapest neighbouring pair.
fn greedyMerge(piles: []const u64) u64 {
    var work: [8]u64 = undefined;
    @memcpy(work[0..piles.len], piles);
    var left = piles.len;
    var total: u64 = 0;
    while (left > 1) {
        var at: usize = 0;
        var lowest: u64 = std.math.maxInt(u64);
        for (0..left - 1) |i| {
            if (work[i] + work[i + 1] < lowest) {
                lowest = work[i] + work[i + 1];
                at = i;
            }
        }
        total += lowest;
        work[at] = lowest;
        for (at + 1..left - 1) |i| work[i] = work[i + 1];
        left -= 1;
    }
    return total;
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("interval.zig");
}
