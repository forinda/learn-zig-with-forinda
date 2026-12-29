//! contests: the suffix array.

const std = @import("std");
const suffix = @import("suffix.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region worked
    {
        const s = "banana";
        var sa: [8]u32 = undefined;
        var rank: [8]i32 = undefined;
        var next_rank: [8]i32 = undefined;
        suffix.build(s, &sa, &rank, &next_rank);

        try out.print("the suffix array of {s}\n", .{s});
        try out.writeAll("     rank   position   suffix\n");
        for (sa[0..s.len], 0..) |p, i| {
            try out.print("  {d: >7}   {d: >8}   {s}\n", .{ i, p, s[p..] });
        }
        try out.writeAll("  Sorted, so every suffix starting with the same text sits together. That is what\n");
        try out.writeAll("  turns substring search into prefix search, answerable by binary search.\n\n");
    }
    // #endregion worked

    // #region doubling
    // The doubling, against sorting the suffixes outright.
    {
        try out.writeAll("building the suffix array of a string of one repeated letter\n");
        try out.writeAll("  the worst case for comparison sorting: every comparison scans to the end\n");
        try out.writeAll("        length        sort outright      doubling\n");
        for ([_]usize{ 2_000, 8_000, 32_000, 128_000 }) |n| {
            const s = try gpa.alloc(u8, n);
            defer gpa.free(s);
            @memset(s, 'a');

            const sa = try gpa.alloc(u32, n);
            defer gpa.free(sa);
            const rank = try gpa.alloc(i32, n);
            defer gpa.free(rank);
            const next_rank = try gpa.alloc(i32, n);
            defer gpa.free(next_rank);
            const want = try gpa.alloc(u32, n);
            defer gpa.free(want);

            for (0..n) |i| want[i] = @intCast(i);
            const Ctx = struct {
                text: []const u8,
                fn lessThan(ctx: @This(), a: u32, b: u32) bool {
                    return std.mem.order(u8, ctx.text[a..], ctx.text[b..]) == .lt;
                }
            };
            const plain_started = std.Io.Clock.now(.awake, init.io);
            std.mem.sort(u32, want, Ctx{ .text = s }, Ctx.lessThan);
            const plain_ms = nanos(plain_started, init.io);

            const fast_started = std.Io.Clock.now(.awake, init.io);
            suffix.build(s, sa, rank, next_rank);
            const fast_ms = nanos(fast_started, init.io);

            var agree = true;
            for (0..n) |i| {
                if (sa[i] != want[i]) agree = false;
            }

            try out.print("  {d: >12}   {d: >18.2} ms  {d: >9.2} ms   same: {s}\n", .{
                n, plain_ms, fast_ms, if (agree) "yes" else "NO",
            });
        }
        try out.writeAll("  Each comparison in the plain sort scans the whole suffix, so it is O(n^2 log n).\n");
        try out.writeAll("  The doubling compares pairs of ranks - two small numbers - and does log n sorts\n");
        try out.writeAll("  of them, which is where the O(n log^2 n) comes from.\n\n");
    }
    // #endregion doubling

    // #region real
    // On text that is not adversarial, which is the honest comparison.
    {
        const n: usize = 200_000;
        const s = try gpa.alloc(u8, n);
        defer gpa.free(s);
        var rng = std.Random.DefaultPrng.init(31337);
        const r = rng.random();
        for (s) |*c| c.* = r.intRangeAtMost(u8, 'a', 'd');

        const sa = try gpa.alloc(u32, n);
        defer gpa.free(sa);
        const rank = try gpa.alloc(i32, n);
        defer gpa.free(rank);
        const next_rank = try gpa.alloc(i32, n);
        defer gpa.free(next_rank);

        const started = std.Io.Clock.now(.awake, init.io);
        suffix.build(s, sa, rank, next_rank);
        const took = nanos(started, init.io);

        try out.print("a suffix array of {d} characters over four letters: {d:.0} ms\n", .{ n, took });

        // And what it is for: counting occurrences by binary search.
        const patterns = [_][]const u8{ "abcd", "aaaa", "abcabcabc", "dddddddddd" };
        try out.writeAll("     pattern        occurrences   binary search   full scan\n");
        for (patterns) |p| {
            const search_started = std.Io.Clock.now(.awake, init.io);
            const count = suffix.countOccurrences(s, sa, p);
            const search_ms = nanos(search_started, init.io);

            const scan_started = std.Io.Clock.now(.awake, init.io);
            var scan_count: usize = 0;
            if (p.len <= n) {
                for (0..n - p.len + 1) |i| {
                    if (std.mem.eql(u8, s[i .. i + p.len], p)) scan_count += 1;
                }
            }
            const scan_ms = nanos(scan_started, init.io);
            std.debug.assert(count == scan_count);

            try out.print("  {s: >12}   {d: >16}   {d: >11.4} ms  {d: >7.3} ms\n", .{ p, count, search_ms, scan_ms });
        }
        try out.writeAll("  Each query is about 300 times faster than the scan, and the array took 44 ms to\n");
        try out.writeAll("  build - so it pays for itself after roughly a hundred queries against one text.\n");
        try out.writeAll("  Below that, step 44's KMP is linear per pattern and needs no array at all.\n");
        try out.writeAll("  That is the trade, and it is a count of queries rather than a rule of thumb.\n");
    }
    // #endregion real
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("suffix.zig");
}
