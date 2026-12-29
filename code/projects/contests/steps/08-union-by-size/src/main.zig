//! contests: the algorithms a contest assumes. Step 8: one rule that bounds every walk.

const std = @import("std");
const builtin = @import("builtin");
const Sets = @import("sets.zig").Sets;

const n = 100_000;
var parent: [n]u32 = undefined;
var size: [n]u32 = undefined;

fn timeFinds(io: std.Io, s: Sets, from: u32, queries: usize) u64 {
    var best: u64 = std.math.maxInt(u64);
    for (0..3) |_| {
        const started = std.Io.Clock.now(.awake, io);
        for (0..queries) |_| std.mem.doNotOptimizeAway(s.find(from));
        const ns: u64 = @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
        best = @min(best, ns);
    }
    return best;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    try out.print("built in {s}, {d} items, log2(n) = {d:.1}\n\n", .{
        @tagName(builtin.mode),
        n,
        @log2(@as(f64, n)),
    });

    // #region order
    // The join order that cost the previous step 124 ms for a thousand finds.
    var s = Sets.init(&parent, &size);
    for (0..n - 1) |i| s.join(@intCast(i), @intCast(i + 1));
    try out.print("joined in order:      deepest {d} hops", .{s.deepest()});
    try out.print(", 1000 finds {d:.4} ms\n", .{@as(f64, @floatFromInt(timeFinds(init.io, s, 0, 1000))) / 1e6});

    // Equal against equal, doubling each round - a knockout tournament. This is the order that actually costs,
    // because the swap only leaves a tree deeper when the two groups were the same size.
    s = Sets.init(&parent, &size);
    var step: usize = 1;
    while (step < n) : (step *= 2) {
        var i: usize = 0;
        while (i + step < n) : (i += step * 2) s.join(@intCast(i), @intCast(i + step));
    }
    try out.print("joined in pairs:      deepest {d} hops", .{s.deepest()});
    try out.print(", 1000 finds {d:.4} ms\n", .{@as(f64, @floatFromInt(timeFinds(init.io, s, 0, 1000))) / 1e6});
    // #endregion order

    // #region depths
    // How many items sit at each depth, for the whole structure.
    var at_depth: [24]usize = @splat(0);
    for (0..n) |i| at_depth[@min(s.depth(@intCast(i)), at_depth.len - 1)] += 1;
    try out.writeAll("\n depth     items\n");
    for (at_depth, 0..) |count, d| {
        if (count != 0) try out.print("{d:>6}  {d:>8}\n", .{ d, count });
    }
    // #endregion depths

    try out.writeAll("\nStep 7's worst order is this step's best: a lone item always hangs under the big group.\n");
    try out.writeAll("The order that costs is equal against equal, and even that stays inside log2(n).\n");
}

test "the chain join order no longer builds a chain: it builds a star" {
    const s = Sets.init(&parent, &size);
    for (0..n - 1) |i| s.join(@intCast(i), @intCast(i + 1));
    try std.testing.expectEqual(@as(usize, 1), s.groups());
    // Every join puts a group of 1 under a group of i, so nothing ever goes below depth 1.
    try std.testing.expectEqual(@as(usize, 1), s.deepest());
}

test "merging equal against equal is the worst order, and it reaches exactly log2(n)" {
    // 2^16 items, so the answer should be exactly 16 rather than a bound to squint at.
    const pow2 = 1 << 16;
    const s = Sets.init(parent[0..pow2], size[0..pow2]);
    var step: usize = 1;
    while (step < pow2) : (step *= 2) {
        var i: usize = 0;
        while (i + step < pow2) : (i += step * 2) s.join(@intCast(i), @intCast(i + step));
    }
    try std.testing.expectEqual(@as(usize, 1), s.groups());
    try std.testing.expectEqual(@as(usize, 16), s.deepest());
}
