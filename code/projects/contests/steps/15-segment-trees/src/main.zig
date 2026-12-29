//! contests: the algorithms a contest assumes. Step 15: range queries for anything that associates.

const std = @import("std");
const builtin = @import("builtin");
const segment = @import("segment.zig");

const n = 1 << 20;
var values: [n]i64 = undefined;
var sum_nodes: [n * 2]i64 = undefined;
var min_nodes: [n * 2]i64 = undefined;
var fenwick: [n + 1]i64 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

fn lowBit(i: usize) usize {
    return i & (0 -% i);
}

/// The previous step's tree, to measure the general structure against the specialised one.
fn fenwickAdd(index: usize, delta: i64) void {
    var i = index + 1;
    while (i <= n) : (i += lowBit(i)) fenwick[i] +%= delta;
}

fn fenwickPrefix(count: usize) i64 {
    var total: i64 = 0;
    var i = count;
    while (i > 0) : (i -= lowBit(i)) total +%= fenwick[i];
    return total;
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

    const sum = segment.SumTree.init(&sum_nodes, &values);
    const min = segment.MinTree.init(&min_nodes, &values);
    @memset(&fenwick, 0);
    for (values, 0..) |x, i| fenwickAdd(i, x);

    // #region agree
    // The two sum structures must agree before either is timed.
    const lo = 1234;
    const hi = 987654;
    try out.print("segment tree {d}\n", .{sum.query(lo, hi)});
    try out.print("Fenwick tree {d}\n", .{fenwickPrefix(hi) -% fenwickPrefix(lo)});
    try out.print("agree: {s}\n\n", .{
        if (sum.query(lo, hi) == fenwickPrefix(hi) -% fenwickPrefix(lo)) "yes" else "NO",
    });
    // #endregion agree

    // #region compare
    const rounds = 200_000;
    var started = std.Io.Clock.now(.awake, init.io);
    var a_total: i64 = 0;
    for (0..rounds) |_| {
        const x = r.uintLessThan(usize, n);
        const y = r.uintLessThan(usize, n);
        a_total +%= fenwickPrefix(@max(x, y)) -% fenwickPrefix(@min(x, y));
    }
    const fen_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    var b_total: i64 = 0;
    for (0..rounds) |_| {
        const x = r.uintLessThan(usize, n);
        const y = r.uintLessThan(usize, n);
        b_total +%= sum.query(@min(x, y), @max(x, y));
    }
    const seg_ns = nowNs(init.io, started);
    std.mem.doNotOptimizeAway(a_total);
    std.mem.doNotOptimizeAway(b_total);

    try out.print("{d} range sums\n", .{rounds});
    try out.print("  Fenwick tree    {d:>8.2} ms   {d} bytes\n", .{
        @as(f64, @floatFromInt(fen_ns)) / 1e6,
        (n + 1) * @sizeOf(i64),
    });
    try out.print("  segment tree    {d:>8.2} ms   {d} bytes\n", .{
        @as(f64, @floatFromInt(seg_ns)) / 1e6,
        n * 2 * @sizeOf(i64),
    });
    try out.print("  segment tree is {d:.2}x the time and 2x the memory, for sums\n\n", .{
        @as(f64, @floatFromInt(seg_ns)) / @as(f64, @floatFromInt(fen_ns)),
    });
    // #endregion compare

    // #region minimum
    // And here is what the extra memory buys: a question a Fenwick tree cannot answer by subtracting.
    started = std.Io.Clock.now(.awake, init.io);
    var smallest: i64 = std.math.maxInt(i64);
    for (0..rounds) |_| {
        const x = r.uintLessThan(usize, n);
        const y = r.uintLessThan(usize, n);
        smallest = @min(smallest, min.query(@min(x, y), @max(x, y) + 1));
    }
    const min_ns = nowNs(init.io, started);
    try out.print("{d} range minimums took {d:.2} ms\n", .{ rounds, @as(f64, @floatFromInt(min_ns)) / 1e6 });
    try out.print("smallest value found anywhere: {d}\n", .{smallest});
    // #endregion minimum

    try out.writeAll("\nA minimum has no inverse, so no prefix trick recovers it. Blocks do.\n");
}

test "the two sum structures agree on the program's own data" {
    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    for (&values) |*x| x.* = r.intRangeAtMost(i64, -1000, 1000);
    const sum = segment.SumTree.init(&sum_nodes, &values);
    @memset(&fenwick, 0);
    for (values, 0..) |x, i| fenwickAdd(i, x);
    for ([_][2]usize{ .{ 0, n }, .{ 1000, 2000 }, .{ 5, 6 } }) |q| {
        try std.testing.expectEqual(fenwickPrefix(q[1]) -% fenwickPrefix(q[0]), sum.query(q[0], q[1]));
    }
}
