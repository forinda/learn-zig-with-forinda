//! contests: the algorithms a contest assumes. Step 10: what "almost constant" is worth measuring.

const std = @import("std");
const builtin = @import("builtin");
const Sets = @import("sets.zig").Sets;

const max_n = 1 << 22;
var parent: [max_n]u32 = undefined;
var size: [max_n]u32 = undefined;

// #region mixed
/// A run of operations of the kind a real problem asks: mostly questions, some joins, in no helpful order.
/// Returns the total hops walked, which is the cost the structure actually paid.
fn mixedRun(s: Sets, count: usize, operations: usize, seed: u64) usize {
    var rng = std.Random.DefaultPrng.init(seed);
    const r = rng.random();
    var hops: usize = 0;
    for (0..operations) |_| {
        const a = r.intRangeLessThan(u32, 0, @intCast(count));
        const b = r.intRangeLessThan(u32, 0, @intCast(count));
        if (r.uintLessThan(u8, 4) == 0) {
            s.join(a, b);
        } else {
            _ = s.findCounting(a, &hops);
            _ = s.findCounting(b, &hops);
        }
    }
    return hops;
}
// #endregion mixed

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    try out.print("built in {s}\n", .{@tagName(builtin.mode)});
    try out.writeAll("Four operations per item, three of them questions. Hops counted before any rewriting.\n\n");
    try out.writeAll("         n   log2(n)     total hops   hops per walk\n");

    var count: usize = 1 << 10;
    while (count <= max_n) : (count *= 4) {
        const s = Sets.init(parent[0..count], size[0..count]);
        const operations = count * 4;
        const hops = mixedRun(s, count, operations, 2026);
        // Three operations in four are questions, and each asks about two items.
        const walks = operations * 3 / 4 * 2;
        try out.print("{d:>10}  {d:>8.0}  {d:>13}  {d:>14.3}\n", .{
            count,
            @log2(@as(f64, @floatFromInt(count))),
            hops,
            @as(f64, @floatFromInt(hops)) / @as(f64, @floatFromInt(walks)),
        });
    }

    try out.writeAll("\nn grows 4096-fold down that table. log2(n) doubles. The cost per walk barely moves.\n");
    try out.writeAll("That is what \"almost constant\" buys you, and it is a measurement, not the proof.\n");
}

test "the cost per walk does not grow with n the way log2(n) does" {
    // The claim this step makes, as a test: 1024 items and 1048576 items cost about the same per walk, even
    // though log2(n) has doubled between them. "About" is generous here on purpose - the point is that it is
    // bounded, not that it is identical.
    var per_walk: [2]f64 = undefined;
    for ([_]usize{ 1 << 10, 1 << 20 }, 0..) |count, i| {
        const s = Sets.init(parent[0..count], size[0..count]);
        const operations = count * 4;
        const hops = mixedRun(s, count, operations, 7);
        per_walk[i] = @as(f64, @floatFromInt(hops)) / @as(f64, @floatFromInt(operations * 3 / 4 * 2));
    }
    // log2 doubled from 10 to 20. If the cost were logarithmic, the ratio would be near 2.
    try std.testing.expect(per_walk[1] / per_walk[0] < 1.5);
}
