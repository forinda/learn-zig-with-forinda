//! contests: the algorithms a contest assumes. Step 2: measuring a growth rate instead of trusting it.

const std = @import("std");
const builtin = @import("builtin");
const measure = @import("measure.zig");

/// Room for the largest run below, filled once and reused: allocating inside a timed loop measures the allocator.
var numbers: [1 << 21]i64 = undefined;

fn fill(n: usize, seed: u64) []i64 {
    var rng = std.Random.DefaultPrng.init(seed);
    const r = rng.random();
    for (numbers[0..n]) |*x| x.* = r.intRangeAtMost(i64, -1000, 1000);
    return numbers[0..n];
}

/// The fastest of `runs` calls, in nanoseconds, measured on the awake clock.
///
/// The minimum, not the mean. Everything that disturbs a timing - another process taking the core, a cache the
/// program did not warm, the clock's own granularity - makes it longer and nothing makes it shorter, so the
/// fastest run is the one with the least noise in it. Averaging keeps the noise and hides how much there was.
fn timeNs(io: std.Io, comptime f: anytype, xs: []const i64, runs: usize) u64 {
    var best: u64 = std.math.maxInt(u64);
    for (0..runs) |_| {
        const started = std.Io.Clock.now(.awake, io);
        std.mem.doNotOptimizeAway(f(xs));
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

    try out.print("built in {s}\n\n", .{@tagName(builtin.mode)});

    // #region linear
    // A linear pass: each doubling of n should take about twice as long.
    try out.writeAll("adding up a slice (best of 9)\n       n        time    vs before   reads as\n");
    var prev: u64 = 0;
    var n: usize = 1 << 17;
    while (n <= 1 << 21) : (n *= 2) {
        const xs = fill(n, 7);
        const ns = timeNs(init.io, measure.total, xs, 9);
        try report(out, n, ns, prev);
        prev = ns;
    }
    // #endregion linear

    // #region quadratic
    // Every pair: each doubling should take about four times as long. Note the much smaller sizes.
    try out.writeAll("\ncounting pairs that sum to zero (best of 5)\n       n        time    vs before   reads as\n");
    prev = 0;
    n = 1024;
    while (n <= 8192) : (n *= 2) {
        const xs = fill(n, 7);
        const ns = timeNs(init.io, measure.zeroPairsQuadratic, xs, 5);
        try report(out, n, ns, prev);
        prev = ns;
    }
    // #endregion quadratic

    try out.writeAll("\nThe second table's n never passes 8192, and it is already the slower of the two.\n");
}

fn report(out: anytype, n: usize, ns: u64, prev: u64) !void {
    try out.print("{d:>8}  {d:>8.3} ms", .{ n, @as(f64, @floatFromInt(ns)) / 1e6 });
    if (prev == 0) {
        try out.writeAll("           -   -\n");
        return;
    }
    const ratio = @as(f64, @floatFromInt(ns)) / @as(f64, @floatFromInt(prev));
    try out.print("  {d:>10.2}   {s}\n", .{ ratio, measure.verdict(ratio).label() });
}
