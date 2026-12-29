//! contests: the algorithms a contest assumes. Step 5: when the worse growth rate wins anyway.

const std = @import("std");
const builtin = @import("builtin");
const search = @import("search.zig");

const max_len = 1 << 16;
var haystack: [max_len]i32 = undefined;
/// Queries drawn in advance, so the timing does not include generating them.
var queries: [1024]i32 = undefined;

fn timeNs(io: std.Io, comptime f: fn ([]const i32, i32) bool, xs: []const i32, runs: usize) u64 {
    var best: u64 = std.math.maxInt(u64);
    for (0..runs) |_| {
        const started = std.Io.Clock.now(.awake, io);
        for (queries) |q| std.mem.doNotOptimizeAway(f(xs, q));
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

    for (&haystack, 0..) |*x, i| x.* = @intCast(i * 2);
    var rng = std.Random.DefaultPrng.init(4);
    const r = rng.random();

    try out.print("built in {s}\n1024 queries per timing, best of 7\n\n", .{@tagName(builtin.mode)});
    try out.writeAll("       n     linear     binary   winner\n");

    var n: usize = 4;
    var crossover: usize = 0;
    while (n <= max_len) : (n *= 4) {
        for (&queries) |*q| q.* = r.intRangeAtMost(i32, 0, @intCast(n * 2));
        const lin = timeNs(init.io, search.linear, haystack[0..n], 7);
        const bin = timeNs(init.io, search.binary, haystack[0..n], 7);
        if (crossover == 0 and bin < lin) crossover = n;
        try out.print("{d:>8}  {d:>7.1}us  {d:>7.1}us   {s}\n", .{
            n,
            @as(f64, @floatFromInt(lin)) / 1000,
            @as(f64, @floatFromInt(bin)) / 1000,
            if (bin < lin) "binary" else "linear",
        });
    }

    try out.print("\nBinary search first wins at n = {d}.\n", .{crossover});
    try out.writeAll("Below that, O(n) beats O(log n) on the same data - the growth rates were never the whole story.\n");
}

test "the haystack the program searches is sorted, so binary search is allowed to be used on it" {
    for (&haystack, 0..) |*x, i| x.* = @intCast(i * 2);
    try std.testing.expect(std.sort.isSorted(i32, &haystack, {}, std.sort.asc(i32)));
}
