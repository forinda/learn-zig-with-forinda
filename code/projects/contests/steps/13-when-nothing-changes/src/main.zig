//! contests: the algorithms a contest assumes. Step 13: range sums when the array never changes.

const std = @import("std");
const builtin = @import("builtin");
const prefix = @import("prefix.zig");

const n = 1 << 20;
var values: [n]i64 = undefined;
var sums: [n + 1]i64 = undefined;

fn fill(seed: u64) void {
    var rng = std.Random.DefaultPrng.init(seed);
    const r = rng.random();
    for (&values) |*x| x.* = r.intRangeAtMost(i64, -1000, 1000);
}

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    fill(2026);
    try out.print("built in {s}, {d} values\n\n", .{ @tagName(builtin.mode), n });

    const queries = 100_000;
    var rng = std.Random.DefaultPrng.init(9);
    const r = rng.random();
    var ranges: [queries][2]usize = undefined;
    for (&ranges) |*q| {
        const a = r.uintLessThan(usize, n);
        const b = r.uintLessThan(usize, n);
        q.* = .{ @min(a, b), @max(a, b) };
    }

    // #region compare
    // The obvious way: add up the range each time it is asked for.
    var started = std.Io.Clock.now(.awake, init.io);
    var total: i64 = 0;
    for (ranges) |q| total +%= prefix.rangeSumBrute(&values, q[0], q[1]);
    const brute_ns = nowNs(init.io, started);

    // With a table built once first.
    started = std.Io.Clock.now(.awake, init.io);
    const p = prefix.build(&values, &sums);
    const build_ns = nowNs(init.io, started);

    started = std.Io.Clock.now(.awake, init.io);
    var fast_total: i64 = 0;
    for (ranges) |q| fast_total +%= prefix.rangeSum(p, q[0], q[1]);
    const fast_ns = nowNs(init.io, started);

    try out.print("same answer both ways: {s}\n\n", .{if (total == fast_total) "yes" else "NO"});
    try out.print("adding up each range   {d:>9.2} ms\n", .{@as(f64, @floatFromInt(brute_ns)) / 1e6});
    try out.print("building the table     {d:>9.2} ms\n", .{@as(f64, @floatFromInt(build_ns)) / 1e6});
    try out.print("then {d} queries   {d:>9.4} ms\n", .{ queries, @as(f64, @floatFromInt(fast_ns)) / 1e6 });
    try out.print("\n{d:.0}x faster, once the table is paid for\n", .{
        @as(f64, @floatFromInt(brute_ns)) / @as(f64, @floatFromInt(fast_ns)),
    });
    // #endregion compare

    // #region updates
    // What it costs when the array does change. One value moves, and the table behind it is wrong.
    try out.writeAll("\nnow with updates mixed in: each one invalidates the table\n");
    try out.writeAll("  updates    rebuilds cost   queries cost      total\n");
    var last_rebuild_ns: u64 = 1;
    for ([_]usize{ 1, 10, 100, 1000 }) |updates| {
        started = std.Io.Clock.now(.awake, init.io);
        for (0..updates) |_| {
            values[r.uintLessThan(usize, n)] +%= 1;
            _ = prefix.build(&values, &sums);
        }
        const rebuild_ns = nowNs(init.io, started);
        if (updates == 1000) last_rebuild_ns = rebuild_ns;
        try out.print("{d:>9}  {d:>13.1} ms  {d:>10.4} ms  {d:>9.1} ms\n", .{
            updates,
            @as(f64, @floatFromInt(rebuild_ns)) / 1e6,
            @as(f64, @floatFromInt(fast_ns)) / 1e6,
            @as(f64, @floatFromInt(rebuild_ns + fast_ns)) / 1e6,
        });
    }
    // #endregion updates

    // Where the table stops being worth it: the rebuilds eat everything the queries saved.
    const saved_ns = brute_ns - fast_ns;
    const per_update_ns = last_rebuild_ns / 1000;
    try out.print("\n{d} queries saved {d:.0} ms; a rebuild costs {d:.2} ms\n", .{
        queries,
        @as(f64, @floatFromInt(saved_ns)) / 1e6,
        @as(f64, @floatFromInt(per_update_ns)) / 1e6,
    });
    try out.print("so the table stops paying at about {d} updates against {d} queries.\n", .{
        saved_ns / @max(per_update_ns, 1),
        queries,
    });
    try out.writeAll("That ratio is against adding each range up, not against a tree: see step 14.\n");
}

test "the table and the obvious answer agree on the program's own data" {
    fill(2026);
    const p = prefix.build(&values, &sums);
    try std.testing.expectEqual(prefix.rangeSumBrute(&values, 1000, 2000), prefix.rangeSum(p, 1000, 2000));
    try std.testing.expectEqual(prefix.rangeSumBrute(&values, 0, n), prefix.rangeSum(p, 0, n));
}
