//! contests: winning and losing positions.

const std = @import("std");
const positions = @import("positions.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region drawn
    {
        var win: [31]bool = undefined;
        positions.subtractionGame(&[_]u64{ 1, 2, 3 }, &win);
        try out.writeAll("the subtraction game {1,2,3}, drawn\n  pile  ");
        for (0..31) |k| try out.print("{d: >2} ", .{k % 10});
        try out.writeAll("\n  verdict");
        for (0..31) |k| try out.print("{s: >2} ", .{if (win[k]) "W" else "L"});
        try out.writeAll("\n  Every fourth entry is a loss, and the table makes that visible in one line.\n");
        try out.writeAll("  The rule follows: whatever you take from a multiple of four, your opponent takes\n");
        try out.writeAll("  the rest of the four and hands you another multiple. From anything else you can\n");
        try out.writeAll("  reach a multiple of four, so you do.\n\n");
    }
    // #endregion drawn

    // #region periods
    // The table turns into a rule, for a range of games.
    {
        try out.writeAll("what the table shows, for several subtraction games\n");
        try out.writeAll("          allowed moves   period   losing remainders\n");
        const games = [_][]const u64{
            &[_]u64{1},
            &[_]u64{ 1, 2 },
            &[_]u64{ 1, 2, 3 },
            &[_]u64{ 1, 3, 4 },
            &[_]u64{ 2, 3 },
            &[_]u64{ 1, 4, 5 },
            &[_]u64{ 2, 3, 5 },
            &[_]u64{ 1, 2, 7 },
        };
        for (games) |allowed| {
            var win: [1001]bool = undefined;
            positions.subtractionGame(allowed, &win);

            var max: usize = 0;
            for (allowed) |a| max = @max(max, @as(usize, @intCast(a)));

            var written: usize = 0;
            try out.writeAll("  ");
            for (allowed) |a| {
                try out.print("{d} ", .{a});
                written += 2;
            }
            while (written < 23) : (written += 1) try out.writeAll(" ");

            if (positions.findPeriod(&win, max)) |p| {
                try out.print("{d: >7}   ", .{p});
                var first = true;
                for (0..p) |rem| {
                    // Read the verdict well past the start, so the steady pattern is what is reported.
                    const k = 500 + rem - (500 % p);
                    if (!win[k]) {
                        if (!first) try out.writeAll(", ");
                        try out.print("{d}", .{k % p});
                        first = false;
                    }
                }
                try out.writeAll("\n");
            } else {
                try out.writeAll("      -   none found\n");
            }
        }
        try out.writeAll("  {1,3,4} has a period of seven, and nothing about the numbers 1, 3 and 4 says so.\n");
        try out.writeAll("  That is the technique: compute a thousand entries, read the period off them,\n");
        try out.writeAll("  prove the rule, then answer for 10^18 in one modulo.\n\n");
    }
    // #endregion periods

    // #region check
    // The rule read off a short table, checked against a long one.
    {
        try out.writeAll("does a period found in 1000 entries hold at 10 million?\n");
        try out.writeAll("          allowed moves   period   holds to 10000000   time to check\n");
        const gpa = std.heap.page_allocator;
        const long_len: usize = 10_000_001;
        const long = try gpa.alloc(bool, long_len);
        defer gpa.free(long);

        for ([_][]const u64{
            &[_]u64{ 1, 2, 3 },
            &[_]u64{ 1, 3, 4 },
            &[_]u64{ 2, 3, 5 },
            &[_]u64{ 1, 2, 7 },
        }) |allowed| {
            var short: [1001]bool = undefined;
            positions.subtractionGame(allowed, &short);
            var max: usize = 0;
            for (allowed) |a| max = @max(max, @as(usize, @intCast(a)));
            const period = positions.findPeriod(&short, max).?;

            const started = std.Io.Clock.now(.awake, init.io);
            positions.subtractionGame(allowed, long);
            var holds = true;
            for (max..long_len - period) |k| {
                if (long[k] != long[k + period]) holds = false;
            }
            const took = nanos(started, init.io);

            var written: usize = 0;
            try out.writeAll("  ");
            for (allowed) |a| {
                try out.print("{d} ", .{a});
                written += 2;
            }
            while (written < 23) : (written += 1) try out.writeAll(" ");
            try out.print("{d: >7}   {s: >17}   {d: >10.0} ms\n", .{
                period, if (holds) "yes" else "NO", took,
            });
        }
        try out.writeAll("  It holds, and it has to: the answer at k depends only on the previous few\n");
        try out.writeAll("  entries, so once a window repeats, everything after it repeats. The check is\n");
        try out.writeAll("  here anyway, because a pattern that held for a thousand and broke at a million\n");
        try out.writeAll("  would invalidate the whole technique, and believing it without looking is how\n");
        try out.writeAll("  people submit a wrong modulo.\n\n");
    }
    // #endregion check

    // #region grid
    // Two dimensions: the table as a picture.
    {
        const n = 11;
        var win: [n * n]bool = undefined;
        positions.twoPileGame(n - 1, n - 1, &win, n);
        try out.writeAll("two piles: take one from either, or one from each\n     ");
        for (0..n) |j| try out.print("{d: >2} ", .{j});
        try out.writeAll("\n");
        for (0..n) |i| {
            try out.print("  {d: >2} ", .{i});
            for (0..n) |j| try out.print("{s: >2} ", .{if (win[i * n + j]) "W" else "L"});
            try out.writeAll("\n");
        }
        try out.writeAll("  The losses sit exactly where both counts are even, and the picture says so\n");
        try out.writeAll("  before any argument does. Once seen, the proof is one line: from even-even every\n");
        try out.writeAll("  move makes a count odd, and from anywhere else some move makes both even.\n");
    }
    // #endregion grid
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("positions.zig");
}
