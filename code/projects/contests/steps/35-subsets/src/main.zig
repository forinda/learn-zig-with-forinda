//! contests: when the state is a set, or a position in the digits.

const std = @import("std");
const subsets = @import("subsets.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;
    var rng = std.Random.DefaultPrng.init(86420);
    const r = rng.random();

    // #region wall
    // The bitmask table's size, which is the whole story of this family: it is fine until it is not, and
    // the line between the two is sharp enough to put a number on.
    {
        try out.writeAll("a tour over n places: what the table costs\n");
        try out.writeAll("   n        cells       memory          steps\n");
        for ([_]u6{ 10, 15, 18, 20, 22, 25 }) |n| {
            const cells = (@as(u64, 1) << n) * n;
            try out.print("  {d: >2}   {d: >10}   {d: >8} MB   {d: >12}\n", .{
                n, cells, cells * @sizeOf(u64) / (1 << 20), cells * n,
            });
        }
        try out.writeAll("  Twenty places is the usual ceiling, and the table is why. Each extra place\n");
        try out.writeAll("  doubles the memory and more than doubles the work, so there is no gentle slope:\n");
        try out.writeAll("  a problem saying n <= 20 is telling you which family it belongs to.\n\n");
    }
    // #endregion wall

    // #region tour
    // The tour itself, at the ceiling, against trying every order.
    {
        try out.writeAll("the cheapest tour, two ways\n");
        try out.writeAll("   n      every order         bitmask      ratio\n");
        for ([_]u5{ 8, 10, 12 }) |n| {
            const cost = try gpa.alloc(u64, @as(usize, n) * n);
            defer gpa.free(cost);
            for (0..n) |a| for (0..n) |b| {
                cost[a * n + b] = if (a == b) 0 else r.intRangeAtMost(u64, 1, 100);
            };

            const brute_started = std.Io.Clock.now(.awake, init.io);
            const by_orders = tourSpec(n, cost, 1, 0, n - 1);
            const brute_ms = nanos(brute_started, init.io);

            const places = @as(usize, 1) << n;
            const table = try gpa.alloc(u64, places * n);
            defer gpa.free(table);
            const fast_started = std.Io.Clock.now(.awake, init.io);
            const by_table = subsets.shortestTour(n, cost, table);
            const fast_ms = nanos(fast_started, init.io);

            std.debug.assert(by_orders == by_table);
            try out.print("  {d: >2}   {d: >12.2} ms   {d: >9.3} ms   {d: >8.0}x\n", .{
                n, brute_ms, fast_ms, brute_ms / fast_ms,
            });
        }

        // And one at the ceiling, where only the table can be run.
        const n: u5 = 20;
        const cost = try gpa.alloc(u64, @as(usize, n) * n);
        defer gpa.free(cost);
        for (0..n) |a| for (0..n) |b| {
            cost[a * n + b] = if (a == b) 0 else r.intRangeAtMost(u64, 1, 100);
        };
        const places = @as(usize, 1) << n;
        const table = try gpa.alloc(u64, places * n);
        defer gpa.free(table);
        const started = std.Io.Clock.now(.awake, init.io);
        const best = subsets.shortestTour(n, cost, table);
        const took = nanos(started, init.io);
        try out.print("  {d: >2}   {s: >12}      {d: >9.0} ms   tour costs {d}\n", .{ n, "19! orders", took, best });
        try out.writeAll("  19 factorial is 1.2*10^17 orders. The table asks 2^20 * 20 questions instead.\n\n");
    }
    // #endregion tour

    // #region digits
    // The digit family, where the input's value is enormous and the table is not.
    {
        try out.writeAll("numbers with no two equal digits in a row, up to a limit\n");
        try out.writeAll("                limit            count      digits   table cells\n");
        for ([_]u64{ 1_000, 1_000_000, 1_000_000_000, 1_000_000_000_000_000_000 }) |limit| {
            const started = std.Io.Clock.now(.awake, init.io);
            const count = subsets.countNoRepeats(limit);
            const took = nanos(started, init.io);
            var len: usize = 0;
            var x = limit;
            while (x > 0) : (x /= 10) len += 1;
            try out.print("  {d: >19}   {d: >14}   {d: >9}   {d: >11}   {d:.4} ms\n", .{
                limit, count, len, len * 11 * 2 * 2, took,
            });
        }
        try out.writeAll("  Nineteen digits, 836 cells, and well under a millisecond for a limit of 10^18.\n");
        try out.writeAll("  Counting them one at a time would take about 30 years at a billion a second.\n");
        try out.writeAll("  The table's size follows the number of digits, never the number itself -\n");
        try out.writeAll("  which is the only reason the question is answerable at all.\n");
    }
    // #endregion digits
}

/// Every order, for the comparison.
fn tourSpec(n: usize, cost: []const u64, visited: u32, at: usize, left: usize) u64 {
    if (left == 0) return cost[at * n + 0];
    var best: u64 = std.math.maxInt(u64) / 4;
    for (0..n) |next| {
        if (visited & (@as(u32, 1) << @intCast(next)) != 0) continue;
        best = @min(best, cost[at * n + next] + tourSpec(n, cost, visited | (@as(u32, 1) << @intCast(next)), next, left - 1));
    }
    return best;
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("subsets.zig");
}
