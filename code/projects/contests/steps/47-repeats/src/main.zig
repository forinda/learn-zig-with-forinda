//! contests: the LCP array and what it answers.

const std = @import("std");
const suffix = @import("suffix.zig");
const repeats = @import("repeats.zig");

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
        var rank_of: [8]u32 = undefined;
        var lcp: [8]u32 = undefined;
        suffix.build(s, &sa, &rank, &next_rank);
        repeats.buildLcp(s, &sa, &rank_of, &lcp);

        try out.print("the suffix and LCP arrays of {s}\n", .{s});
        try out.writeAll("     rank   position   suffix     shares with the next\n");
        for (sa[0..s.len], 0..) |p, i| {
            if (i + 1 < s.len) {
                try out.print("  {d: >7}   {d: >8}   {s: <8}   {d}\n", .{ i, p, s[p..], lcp[i] });
            } else {
                try out.print("  {d: >7}   {d: >8}   {s: <8}   -\n", .{ i, p, s[p..] });
            }
        }
        const longest = repeats.longestRepeated(s, &sa, &lcp);
        try out.print("  longest repeated substring: {s} ({d} characters, at position {d})\n", .{
            s[longest.at .. longest.at + longest.len], longest.len, longest.at,
        });
        try out.print("  distinct substrings: {d}\n", .{repeats.distinctSubstrings(s, &sa, &lcp)});
        try out.writeAll("  The largest LCP entry IS the longest repeated substring: two occurrences of the\n");
        try out.writeAll("  same text are two suffixes sharing that prefix, and sorting puts them adjacent.\n\n");
    }
    // #endregion worked

    // #region counting
    // Counting distinct substrings: this step's O(n log n) against step 45's O(n^2).
    {
        try out.writeAll("counting distinct substrings of random text over two letters\n");
        try out.writeAll("        length         suffix array     answer\n");
        for ([_]usize{ 10_000, 50_000, 200_000 }) |n| {
            const s = try gpa.alloc(u8, n);
            defer gpa.free(s);
            var rng = std.Random.DefaultPrng.init(11);
            const r = rng.random();
            for (s) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');

            const sa = try gpa.alloc(u32, n);
            defer gpa.free(sa);
            const rank = try gpa.alloc(i32, n);
            defer gpa.free(rank);
            const next_rank = try gpa.alloc(i32, n);
            defer gpa.free(next_rank);
            const rank_of = try gpa.alloc(u32, n);
            defer gpa.free(rank_of);
            const lcp = try gpa.alloc(u32, n);
            defer gpa.free(lcp);

            const started = std.Io.Clock.now(.awake, init.io);
            suffix.build(s, sa, rank, next_rank);
            repeats.buildLcp(s, sa, rank_of, lcp);
            const count = repeats.distinctSubstrings(s, sa, lcp);
            const took = nanos(started, init.io);

            try out.print("  {d: >12}   {d: >15.0} ms   {d}\n", .{ n, took, count });
        }
        try out.writeAll("  Step 45 did this in O(n^2) and stopped being usable in the low thousands.\n");
        try out.writeAll("  The sum of suffix lengths minus the sum of LCPs is the same count in one pass:\n");
        try out.writeAll("  each suffix contributes its length in prefixes, less the ones its predecessor\n");
        try out.writeAll("  in sorted order already contributed.\n\n");
    }
    // #endregion counting

    // #region longest
    // The longest repeated substring, at a size where it is not obvious.
    {
        const n: usize = 500_000;
        const s = try gpa.alloc(u8, n);
        defer gpa.free(s);
        var rng = std.Random.DefaultPrng.init(2024);
        const r = rng.random();
        for (s) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');

        const sa = try gpa.alloc(u32, n);
        defer gpa.free(sa);
        const rank = try gpa.alloc(i32, n);
        defer gpa.free(rank);
        const next_rank = try gpa.alloc(i32, n);
        defer gpa.free(next_rank);
        const rank_of = try gpa.alloc(u32, n);
        defer gpa.free(rank_of);
        const lcp = try gpa.alloc(u32, n);
        defer gpa.free(lcp);

        const started = std.Io.Clock.now(.awake, init.io);
        suffix.build(s, sa, rank, next_rank);
        repeats.buildLcp(s, sa, rank_of, lcp);
        const longest = repeats.longestRepeated(s, sa, lcp);
        const took = nanos(started, init.io);

        // Verify it really occurs twice, by scanning.
        var occurrences: usize = 0;
        for (0..n - longest.len + 1) |i| {
            if (std.mem.eql(u8, s[i .. i + longest.len], s[longest.at .. longest.at + longest.len])) occurrences += 1;
        }

        try out.print("the longest repeated substring of {d} random characters over two letters\n", .{n});
        try out.print("  {d} characters long, found in {d:.0} ms\n", .{ longest.len, took });
        try out.print("  it really occurs {d} times, checked by scanning\n", .{occurrences});
        try out.print("  chance says about {d:.0}: there are n^2/2 pairs of positions and each agrees\n", .{
            @log2(@as(f64, @floatFromInt(n)) * @as(f64, @floatFromInt(n)) / 2),
        });
        try out.writeAll("  for k characters with probability 2^-k, so the longest is about log2(n^2/2).\n");
        try out.writeAll("  Measuring against that prediction is how you tell a correct answer from a\n");
        try out.writeAll("  plausible one - a bug here would give a number too large or too small to fit.\n");
    }
    // #endregion longest
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("suffix.zig");
    _ = @import("repeats.zig");
}
