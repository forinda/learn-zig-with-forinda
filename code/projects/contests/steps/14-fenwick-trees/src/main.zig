//! contests: the algorithms a contest assumes. Step 14: range sums that survive updates.

const std = @import("std");
const builtin = @import("builtin");
const Fenwick = @import("fenwick.zig").Fenwick;

const n = 1 << 20;
var values: [n]i64 = undefined;
var tree: [n + 1]i64 = undefined;
var sums: [n + 1]i64 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

/// Rebuild a plain prefix table, which is what the previous step had to do after every update.
fn rebuildPrefix() void {
    sums[0] = 0;
    for (values, 0..) |x, i| sums[i + 1] = sums[i] +% x;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    for (&values) |*x| x.* = r.intRangeAtMost(i64, -1000, 1000);

    try out.print("built in {s}, {d} values\n\n", .{ @tagName(builtin.mode), n });

    const f = Fenwick.init(&tree);
    f.fill(&values);

    // The two must agree before either is timed.
    rebuildPrefix();
    const check_lo = 1234;
    const check_hi = 987654;
    try out.print("prefix table and Fenwick tree agree: {s}\n\n", .{
        if (sums[check_hi] - sums[check_lo] == f.rangeSum(check_lo, check_hi)) "yes" else "NO",
    });

    // #region mixed
    // A run of operations in the proportions a problem actually asks, each measured both ways.
    try out.writeAll("10000 operations, varying how many are updates\n");
    try out.writeAll(" updates   queries    prefix table      Fenwick      ratio\n");

    for ([_]usize{ 0, 10, 100, 1000, 5000, 9000 }) |updates| {
        const queries = 10_000 - updates;

        var started = std.Io.Clock.now(.awake, init.io);
        for (0..updates) |_| {
            values[r.uintLessThan(usize, n)] +%= 1;
            rebuildPrefix();
        }
        var total: i64 = 0;
        for (0..queries) |_| {
            const a = r.uintLessThan(usize, n);
            const b = r.uintLessThan(usize, n);
            total +%= sums[@max(a, b)] -% sums[@min(a, b)];
        }
        const prefix_ns = nowNs(init.io, started);

        started = std.Io.Clock.now(.awake, init.io);
        for (0..updates) |_| f.add(r.uintLessThan(usize, n), 1);
        var fen_total: i64 = 0;
        for (0..queries) |_| {
            const a = r.uintLessThan(usize, n);
            const b = r.uintLessThan(usize, n);
            fen_total +%= f.rangeSum(@min(a, b), @max(a, b));
        }
        const fenwick_ns = nowNs(init.io, started);
        std.mem.doNotOptimizeAway(total);
        std.mem.doNotOptimizeAway(fen_total);

        try out.print("{d:>8}  {d:>8}  {d:>11.2} ms  {d:>8.2} ms  {d:>9.1}x\n", .{
            updates,
            queries,
            @as(f64, @floatFromInt(prefix_ns)) / 1e6,
            @as(f64, @floatFromInt(fenwick_ns)) / 1e6,
            @as(f64, @floatFromInt(prefix_ns)) / @as(f64, @floatFromInt(fenwick_ns)),
        });
    }
    // #endregion mixed

    try out.writeAll("\nWith no updates the prefix table wins: two reads beats twenty.\n");
    try out.writeAll("One update in a thousand is already enough to turn it round.\n");
}

test "the Fenwick tree agrees with a freshly built prefix table on the program's own data" {
    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    for (&values) |*x| x.* = r.intRangeAtMost(i64, -1000, 1000);
    const f = Fenwick.init(&tree);
    f.fill(&values);
    rebuildPrefix();
    for ([_][2]usize{ .{ 0, n }, .{ 5, 6 }, .{ 1000, 2000 }, .{ 0, 1 } }) |q| {
        try std.testing.expectEqual(sums[q[1]] -% sums[q[0]], f.rangeSum(q[0], q[1]));
    }
}
