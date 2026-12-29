//! contests: the algorithms a contest assumes. Step 17: choosing between them.

const std = @import("std");
const builtin = @import("builtin");
const segment = @import("segment.zig");
const SparseMin = @import("sparse.zig").SparseMin;

const n = 1 << 20;
const depth = 21;
var values: [n]i64 = undefined;
var min_nodes: [n * 2]i64 = undefined;
var levels: [depth][n]i64 = undefined;
var rows: [depth][]i64 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    for (&values) |*x| x.* = r.intRangeAtMost(i64, -1_000_000, 1_000_000);
    for (0..depth) |k| rows[k] = &levels[k];

    try out.print("built in {s}, {d} values\n\n", .{ @tagName(builtin.mode), n });

    // #region build
    // What each structure costs to set up.
    var started = std.Io.Clock.now(.awake, init.io);
    const tree = segment.MinTree.init(&min_nodes, &values);
    const tree_build_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    const table = SparseMin.init(&rows, &values);
    const table_build_ns = nowNs(init.io, started);
    // #endregion build

    // The two must agree before either is timed.
    var same = true;
    for (0..1000) |_| {
        const a = r.uintLessThan(usize, n);
        const b = r.uintLessThan(usize, n);
        const lo = @min(a, b);
        const hi = @max(a, b) + 1;
        if (tree.query(lo, hi) != table.query(lo, hi)) same = false;
    }
    try out.print("segment tree and sparse table agree on 1000 ranges: {s}\n\n", .{if (same) "yes" else "NO"});

    // #region query
    const rounds = 1_000_000;
    started = std.Io.Clock.now(.awake, init.io);
    var a_best: i64 = std.math.maxInt(i64);
    for (0..rounds) |_| {
        const a = r.uintLessThan(usize, n);
        const b = r.uintLessThan(usize, n);
        a_best = @min(a_best, tree.query(@min(a, b), @max(a, b) + 1));
    }
    const tree_query_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    var b_best: i64 = std.math.maxInt(i64);
    for (0..rounds) |_| {
        const a = r.uintLessThan(usize, n);
        const b = r.uintLessThan(usize, n);
        b_best = @min(b_best, table.query(@min(a, b), @max(a, b) + 1));
    }
    const table_query_ns = nowNs(init.io, started);
    std.mem.doNotOptimizeAway(a_best);
    std.mem.doNotOptimizeAway(b_best);
    // #endregion query

    try out.writeAll("range minimum, 1000000 queries\n");
    try out.writeAll("                    build      queries        memory   updates\n");
    try out.print("  segment tree   {d:>7.1} ms  {d:>8.1} ms  {d:>10} MB       yes\n", .{
        @as(f64, @floatFromInt(tree_build_ns)) / 1e6,
        @as(f64, @floatFromInt(tree_query_ns)) / 1e6,
        n * 2 * @sizeOf(i64) / (1 << 20),
    });
    try out.print("  sparse table   {d:>7.1} ms  {d:>8.1} ms  {d:>10} MB        no\n", .{
        @as(f64, @floatFromInt(table_build_ns)) / 1e6,
        @as(f64, @floatFromInt(table_query_ns)) / 1e6,
        depth * n * @sizeOf(i64) / (1 << 20),
    });
    try out.print("\nqueries: sparse table is {d:.1}x faster\n", .{
        @as(f64, @floatFromInt(tree_query_ns)) / @as(f64, @floatFromInt(table_query_ns)),
    });
    try out.print("build:   sparse table is {d:.1}x slower, and uses {d:.0}x the memory\n", .{
        @as(f64, @floatFromInt(table_build_ns)) / @as(f64, @floatFromInt(tree_build_ns)),
        @as(f64, depth) / 2.0,
    });

    // Where the build cost is repaid.
    const saved_per_query = (@as(f64, @floatFromInt(tree_query_ns)) - @as(f64, @floatFromInt(table_query_ns))) / rounds;
    const extra_build = @as(f64, @floatFromInt(table_build_ns)) - @as(f64, @floatFromInt(tree_build_ns));
    try out.print("\nThe extra build pays for itself after about {d:.0} queries.\n", .{extra_build / saved_per_query});
    try out.writeAll("An update resets that count: the table is rebuilt and starts repaying from zero.\n");
}

test "the two structures agree on the program's own data" {
    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    for (&values) |*x| x.* = r.intRangeAtMost(i64, -1_000_000, 1_000_000);
    for (0..depth) |k| rows[k] = &levels[k];
    const tree = segment.MinTree.init(&min_nodes, &values);
    const table = SparseMin.init(&rows, &values);
    for ([_][2]usize{ .{ 0, n }, .{ 1, 2 }, .{ 1000, 2000 }, .{ n - 1, n } }) |q| {
        try std.testing.expectEqual(tree.query(q[0], q[1]), table.query(q[0], q[1]));
    }
}
