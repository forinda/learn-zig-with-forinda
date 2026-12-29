//! contests: the prefix function, and matching in linear time.

const std = @import("std");
const borders = @import("borders.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region worked
    {
        const word = "ababcababa";
        var border: [16]usize = undefined;
        borders.prefixFunction(word, &border);

        try out.print("the prefix function of {s}\n  ", .{word});
        for (word) |c| try out.print("{c} ", .{c});
        try out.writeAll("\n  ");
        for (border[0..word.len]) |b| try out.print("{d} ", .{b});
        try out.writeAll("\n  At index 8 the answer is 4: abab is both a prefix and a suffix of ababcabab.\n");
        try out.writeAll("  At index 9 it drops to 3, because the final a leaves only aba matching.\n");
        try out.writeAll("  A failed comparison at position k means the last k characters already matched.\n");
        try out.writeAll("  This table is what lets you keep that instead of starting over.\n\n");
    }
    // #endregion worked

    // #region adversary
    // The input that makes the obvious scan quadratic.
    {
        try out.writeAll("matching a*b in a string of a, which is the scan's worst case\n");
        try out.writeAll("          text     pattern         scan          KMP\n");
        for ([_]usize{ 2_000, 8_000, 32_000, 128_000 }) |n| {
            const m = n / 2;
            const text = try gpa.alloc(u8, n);
            defer gpa.free(text);
            @memset(text, 'a');
            const pattern = try gpa.alloc(u8, m);
            defer gpa.free(pattern);
            @memset(pattern, 'a');
            pattern[m - 1] = 'b'; // never matches, but every attempt runs almost to the end

            const border = try gpa.alloc(usize, m);
            defer gpa.free(border);
            const found = try gpa.alloc(usize, n);
            defer gpa.free(found);

            const scan_started = std.Io.Clock.now(.awake, init.io);
            var scan_count: usize = 0;
            for (0..n - m + 1) |i| {
                if (std.mem.eql(u8, text[i .. i + m], pattern)) scan_count += 1;
            }
            const scan_ms = nanos(scan_started, init.io);

            const kmp_started = std.Io.Clock.now(.awake, init.io);
            const kmp_count = borders.findAll(text, pattern, border, found);
            const kmp_ms = nanos(kmp_started, init.io);

            try out.print("  {d: >12}  {d: >10}  {d: >9.2} ms  {d: >8.3} ms   both found {d}\n", .{
                n, m, scan_ms, kmp_ms, scan_count,
            });
            std.debug.assert(scan_count == kmp_count);
        }
        try out.writeAll("  Each row quadruples the length, so a quadratic scan should cost about 16x more,\n");
        try out.writeAll("  and it costs 12x then 22x - quadratic, bracketed by cache and vectorised compare.\n");
        try out.writeAll("  Every one of the n/2 attempts compares almost m characters before failing on\n");
        try out.writeAll("  the last one, which is where the n*m comes from.\n");
        try out.writeAll("  KMP's text pointer never goes backwards, so it is linear - and this is a case\n");
        try out.writeAll("  a contest will actually give you, not a theoretical worry.\n\n");
    }
    // #endregion adversary

    // #region periods
    // The prefix function answers a question that has nothing to do with matching.
    {
        try out.writeAll("the shortest string whose repetition gives the whole\n");
        try out.writeAll("                  string     border   period   repeats a shorter piece\n");
        for ([_][]const u8{ "ababab", "aaaa", "abcde", "ababa", "abcabcabc", "abcabcab" }) |word| {
            var border: [16]usize = undefined;
            borders.prefixFunction(word, &border);
            const b = border[word.len - 1];
            const period = word.len - b;
            // period == len means the whole string, which is not a shorter piece.
            const repeats = period < word.len and word.len % period == 0;
            try out.print("  {s: >22}   {d: >8}   {d: >6}   {s}\n", .{
                word, b, period, if (repeats) "yes" else "no",
            });
        }
        try out.writeAll("  n - border[n-1] is the period, and the string is a repetition exactly when that\n");
        try out.writeAll("  divides n. Note ababa: its period is 2 and 5 is not divisible by 2, so it is\n");
        try out.writeAll("  not ab repeated - the divisibility check is not a detail, it is the answer.\n");
    }
    // #endregion periods
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("borders.zig");
}
