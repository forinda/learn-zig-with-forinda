//! contests: the algorithms a contest assumes. Step 16: updating a range as cheaply as reading one.

const std = @import("std");
const builtin = @import("builtin");
const LazySum = @import("lazy.zig").LazySum;

const n = 1 << 18;
var values: [n]i64 = undefined;
var sums: [n * 4]i64 = undefined;
var pending: [n * 4]i64 = undefined;

fn nowNs(io: std.Io, started: std.Io.Timestamp) u64 {
    return @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    @memset(&values, 0);
    try out.print("built in {s}, {d} values\n\n", .{ @tagName(builtin.mode), n });

    const t = LazySum.init(&sums, &pending, &values);
    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();

    // #region compare
    // 20000 range updates, each over a wide stretch, done both ways.
    const rounds = 20_000;
    const width = n / 2;

    // The obvious version: add to every value in the range.
    var started = std.Io.Clock.now(.awake, init.io);
    for (0..rounds) |_| {
        const from = r.uintLessThan(usize, n - width);
        for (values[from .. from + width]) |*x| x.* +%= 1;
    }
    const plain_ns = nowNs(init.io, started);

    // The lazy tree.
    started = std.Io.Clock.now(.awake, init.io);
    rng = std.Random.DefaultPrng.init(2026);
    for (0..rounds) |_| {
        const from = r.uintLessThan(usize, n - width);
        t.addRange(from, from + width, 1);
    }
    const lazy_ns = nowNs(init.io, started);

    // Same seed, same updates, so the totals must match.
    var want: i64 = 0;
    for (values) |x| want +%= x;
    try out.print("{d} updates of {d} values each\n", .{ rounds, width });
    try out.print("  touching every value   {d:>8.1} ms\n", .{@as(f64, @floatFromInt(plain_ns)) / 1e6});
    try out.print("  lazy tree              {d:>8.2} ms\n", .{@as(f64, @floatFromInt(lazy_ns)) / 1e6});
    try out.print("  {d:.0}x faster, and both totals are {d}: {s}\n\n", .{
        @as(f64, @floatFromInt(plain_ns)) / @as(f64, @floatFromInt(lazy_ns)),
        want,
        if (want == t.rangeSum(0, n)) "agreed" else "DISAGREED",
    });
    // #endregion compare

    // #region width
    // Where the saving comes from: the lazy cost does not care how wide the range is.
    try out.writeAll("1000 updates, varying the width\n");
    try out.writeAll("     width   every value       lazy tree      ratio\n");
    for ([_]usize{ 1, 16, 1024, n / 4, n }) |w| {
        started = std.Io.Clock.now(.awake, init.io);
        for (0..1000) |_| {
            const from = r.uintLessThan(usize, n - w + 1);
            for (values[from .. from + w]) |*x| x.* +%= 1;
        }
        const a = nowNs(init.io, started);

        started = std.Io.Clock.now(.awake, init.io);
        for (0..1000) |_| {
            const from = r.uintLessThan(usize, n - w + 1);
            t.addRange(from, from + w, 1);
        }
        const b = nowNs(init.io, started);

        try out.print("{d:>10}  {d:>11.3} ms  {d:>12.3} ms  {d:>8.1}x\n", .{
            w,
            @as(f64, @floatFromInt(a)) / 1e6,
            @as(f64, @floatFromInt(b)) / 1e6,
            @as(f64, @floatFromInt(a)) / @as(f64, @floatFromInt(b)),
        });
    }
    // #endregion width

    try out.writeAll("\nThe left column grows with the width. The right one does not.\n");
}

test "the lazy tree and a plain array agree after the same wide updates" {
    @memset(&values, 0);
    const t = LazySum.init(&sums, &pending, &values);
    var rng = std.Random.DefaultPrng.init(5);
    const r = rng.random();
    for (0..200) |_| {
        const from = r.uintLessThan(usize, n / 2);
        const to = from + r.uintLessThan(usize, n / 2);
        for (values[from..to]) |*x| x.* +%= 3;
        t.addRange(from, to, 3);
    }
    var want: i64 = 0;
    for (values) |x| want +%= x;
    try std.testing.expectEqual(want, t.rangeSum(0, n));
}
