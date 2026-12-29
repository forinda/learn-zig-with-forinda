//! contests: the algorithms a contest assumes. Step 7: asking what belongs with what.

const std = @import("std");
const builtin = @import("builtin");
const Sets = @import("sets.zig").Sets;

const n = 100_000;
var parent: [n]u32 = undefined;

/// Nanoseconds for `queries` calls to find, starting from the deepest item.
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

    try out.print("built in {s}, {d} items\n\n", .{ @tagName(builtin.mode), n });

    // #region chain
    // Joining neighbours in order. Every join points the old root at the new one, so the tree becomes a chain.
    var s = Sets.init(&parent);
    for (0..n - 1) |i| s.join(@intCast(i), @intCast(i + 1));
    try out.print("joined in order:  1 group, item 0 is {d} hops from its root\n", .{s.depth(0)});
    const chain_ns = timeFinds(init.io, s, 0, 1000);
    try out.print("                  1000 finds took {d:.1} ms\n\n", .{@as(f64, @floatFromInt(chain_ns)) / 1e6});
    // #endregion chain

    // #region star
    // The same groups, joined in a different order: everything onto item 0's root.
    s = Sets.init(&parent);
    for (1..n) |i| s.join(@intCast(i), 0);
    try out.print("joined onto one:  1 group, item 0 is {d} hops from its root\n", .{s.depth(0)});
    const star_ns = timeFinds(init.io, s, 1, 1000);
    try out.print("                  1000 finds took {d:.4} ms\n", .{@as(f64, @floatFromInt(star_ns)) / 1e6});
    // #endregion star

    try out.print("\nSame groups, same answers, {d:.0}x the cost. The order the joins arrive in is not yours to choose.\n", .{
        @as(f64, @floatFromInt(chain_ns)) / @as(f64, @floatFromInt(star_ns)),
    });
}

test "both join orders end with every item in one group" {
    var s = Sets.init(&parent);
    for (0..n - 1) |i| s.join(@intCast(i), @intCast(i + 1));
    try std.testing.expectEqual(@as(usize, 1), s.groups());

    s = Sets.init(&parent);
    for (1..n) |i| s.join(@intCast(i), 0);
    try std.testing.expectEqual(@as(usize, 1), s.groups());
}
