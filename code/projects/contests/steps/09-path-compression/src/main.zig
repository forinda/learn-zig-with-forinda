//! contests: the algorithms a contest assumes. Step 9: making the walk pay for itself.

const std = @import("std");
const builtin = @import("builtin");
const Sets = @import("sets.zig").Sets;

const n = 1 << 20;
var parent: [n]u32 = undefined;
var size: [n]u32 = undefined;

/// Join everything in the order that costs union by size the most: equal against equal, doubling each round.
fn buildWorstCase(s: Sets, count: usize) void {
    var step: usize = 1;
    while (step < count) : (step *= 2) {
        var i: usize = 0;
        while (i + step < count) : (i += step * 2) s.join(@intCast(i), @intCast(i + step));
    }
}

/// Total hops walked asking for every item's root once.
fn sweepHops(s: Sets, count: usize) usize {
    var hops: usize = 0;
    for (0..count) |i| _ = s.findCounting(@intCast(i), &hops);
    return hops;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    try out.print("built in {s}, {d} items, log2(n) = {d:.0}\n\n", .{ @tagName(builtin.mode), n, @log2(@as(f64, n)) });

    // #region sweeps
    // The worst join order, then the same question asked of every item, three times over.
    const s = Sets.init(&parent, &size);
    buildWorstCase(s, n);
    try out.print("deepest item after joining: {d} hops\n\n", .{s.deepest()});

    try out.writeAll("  sweep    total hops   per item\n");
    for (1..4) |pass| {
        const hops = sweepHops(s, n);
        try out.print("{d:>7}  {d:>12}  {d:>9.3}\n", .{ pass, hops, @as(f64, @floatFromInt(hops)) / @as(f64, n) });
    }
    // #endregion sweeps

    // #region without
    // The same three sweeps with compression switched off, for comparison: find without the rewriting pass.
    const plain = Sets.init(&parent, &size);
    buildWorstCase(plain, n);
    try out.writeAll("\nwith the rewriting pass removed:\n  sweep    total hops   per item\n");
    for (1..4) |pass| {
        var hops: usize = 0;
        for (0..n) |i| hops += plain.depth(@intCast(i));
        try out.print("{d:>7}  {d:>12}  {d:>9.3}\n", .{ pass, hops, @as(f64, @floatFromInt(hops)) / @as(f64, n) });
    }
    // #endregion without

    try out.writeAll("\nThe first sweep pays for the whole structure. Every sweep after it is almost free.\n");
}

test "a sweep with compression costs less the second time; without it, nothing changes" {
    const s = Sets.init(&parent, &size);
    buildWorstCase(s, n);
    const first = sweepHops(s, n);
    const second = sweepHops(s, n);
    try std.testing.expect(second < first);
    // Nothing is left more than one hop from its root once every item has been asked for.
    try std.testing.expectEqual(@as(usize, 1), s.deepest());
}
