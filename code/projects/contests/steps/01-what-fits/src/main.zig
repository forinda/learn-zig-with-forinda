//! contests: the algorithms a contest assumes. Step 1: what fits in the time you are given.

const std = @import("std");
const builtin = @import("builtin");
const budget = @import("budget.zig");
const Growth = budget.Growth;

/// Count to `n` in a way the optimiser cannot delete, so the timing measures something real.
fn work(n: u64) u64 {
    var sum: u64 = 0;
    var i: u64 = 0;
    while (i < n) : (i += 1) sum +%= i ^ (sum >> 3);
    return sum;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region measure
    // Measure this machine instead of quoting a number from a blog post. One pass warms the cache up so the
    // first timing is not the odd one out.
    _ = work(1_000_000);
    const n: u64 = 100_000_000;
    // The clock comes from `init.io`: an awake clock only ever moves forward, so a measurement cannot come out
    // negative the way a wall clock's can when something else resets it mid-run.
    const started = std.Io.Clock.now(.awake, init.io);
    std.mem.doNotOptimizeAway(work(n));
    const elapsed_ns: u64 = @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, init.io)).nanoseconds, 1));
    const per_second = n * std.time.ns_per_s / elapsed_ns;

    try out.print("{d} simple operations took {d:.3} s, built in {s}\n", .{ n, @as(f64, @floatFromInt(elapsed_ns)) / 1e9, @tagName(builtin.mode) });
    try out.print("so this machine does about {d} of them a second\n\n", .{per_second});
    // #endregion measure

    // #region table
    // One second's worth of operations is the budget. Which growth rates stay inside it?
    const sizes = [_]u64{ 20, 1_000, 100_000, 1_000_000 };
    try out.writeAll("growth         ");
    for (sizes) |s| try out.print("{d:>12}", .{s});
    try out.writeAll("\n");
    for (std.enums.values(Growth)) |g| {
        try out.print("{s:<15}", .{g.label()});
        for (sizes) |s| try out.print("{s:>12}", .{if (budget.fits(g, s, per_second)) "fits" else "no"});
        try out.writeAll("\n");
    }
    // #endregion table

    try out.writeAll("\nRead the row, not the column: the question is never \"is n^2 slow?\" but \"is n^2 slow at this n?\"\n");
}

test "the work loop returns something, so the optimiser has to run it" {
    try std.testing.expect(work(1_000) != 0);
}
