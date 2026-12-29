//! contests: the Z function.

const std = @import("std");
const zfunc = @import("zfunc.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region worked
    {
        const word = "aabaabaaa";
        var z: [16]usize = undefined;
        zfunc.zFunction(word, &z);

        try out.print("the Z function of {s}\n  ", .{word});
        for (word) |c| try out.print("{c} ", .{c});
        try out.writeAll("\n  ");
        for (z[0..word.len]) |v| try out.print("{d} ", .{v});
        try out.writeAll("\n  z[3] is 5: from position 3 the string reads aabaa, matching the first five, and\n");
        try out.writeAll("  stopping because s[5] is b where s[8] is a. That sets the window to [3, 8), and\n");
        try out.writeAll("  z[4] is then read off z[1] with no comparing at all.\n");
        try out.writeAll("  The window is the saving made visible, which is why this is easier to derive\n");
        try out.writeAll("  than the prefix function even though the two carry the same information.\n\n");
    }
    // #endregion worked

    // #region linear
    // That it really is linear, counted rather than argued.
    {
        try out.writeAll("character comparisons the Z function makes\n");
        try out.writeAll("        length   all one letter   two letters   90 symbols cycling\n");
        for ([_]usize{ 1_000, 10_000, 100_000, 1_000_000 }) |n| {
            const s = try gpa.alloc(u8, n);
            defer gpa.free(s);
            const z = try gpa.alloc(usize, n);
            defer gpa.free(z);

            @memset(s, 'a');
            const same = countComparisons(s, z);

            var rng = std.Random.DefaultPrng.init(42);
            const r = rng.random();
            for (s) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
            const two = countComparisons(s, z);

            for (s, 0..) |*c, i| c.* = @intCast(32 + i % 90);
            const all = countComparisons(s, z);

            try out.print("  {d: >12}   {d: >14}   {d: >11}   {d: >18}\n", .{ n, same, two, all });
        }
        try out.writeAll("  Every column is at most about 2n, whatever the input. The reason is that a\n");
        try out.writeAll("  successful comparison pushes r forward and r never goes back, so the comparisons\n");
        try out.writeAll("  that succeed are bounded by n - and each position makes at most one that fails.\n\n");
    }
    // #endregion linear

    // #region distinct
    // Counting distinct substrings, which is what the Z function is for here.
    {
        try out.writeAll("how many distinct substrings a string has\n");
        try out.writeAll("        length   all one letter      two letters   90 cycling   most possible\n");
        for ([_]usize{ 100, 400, 1_600 }) |n| {
            const s = try gpa.alloc(u8, n);
            defer gpa.free(s);
            const scratch = try gpa.alloc(u8, n);
            defer gpa.free(scratch);
            const z = try gpa.alloc(usize, n);
            defer gpa.free(z);

            @memset(s, 'a');
            const same = zfunc.distinctSubstrings(s, scratch, z);

            var rng = std.Random.DefaultPrng.init(7);
            const r = rng.random();
            for (s) |*c| c.* = r.intRangeAtMost(u8, 'a', 'b');
            const two = zfunc.distinctSubstrings(s, scratch, z);

            for (s, 0..) |*c, i| c.* = @intCast(32 + i % 90);
            const all = zfunc.distinctSubstrings(s, scratch, z);

            const most = @as(u64, n) * (n + 1) / 2;
            try out.print("  {d: >12}   {d: >14}   {d: >14}   {d: >10}   {d: >13}\n", .{ n, same, two, all, most });
        }
        try out.writeAll("  All one letter gives exactly n, the fewest any string can have. Two random letters\n");
        try out.writeAll("  reach 99 percent of the maximum at n = 1600, because random text repeats little.\n");
        try out.writeAll("  The last column cycles 90 symbols, so past 90 characters it repeats heavily and\n");
        try out.writeAll("  counts FEWER distinct substrings than two random letters - a reminder that the\n");
        try out.writeAll("  alphabet size is not what decides this, the repetition is.\n");
        try out.writeAll("  This is O(n^2), fine to a few thousand; past that the next step's suffix array\n");
        try out.writeAll("  does the same count in O(n log n), and knowing which the limit allows is the skill.\n");
    }
    // #endregion distinct
}

/// Run the same algorithm, counting the character comparisons.
fn countComparisons(s: []const u8, z: []usize) u64 {
    var comparisons: u64 = 0;
    z[0] = s.len;
    var l: usize = 0;
    var r: usize = 0;
    for (1..s.len) |i| {
        var k: usize = 0;
        if (i < r) k = @min(r - i, z[i - l]);
        while (i + k < s.len) {
            comparisons += 1;
            if (s[k] != s[i + k]) break;
            k += 1;
        }
        z[i] = k;
        if (i + k > r) {
            l = i;
            r = i + k;
        }
    }
    return comparisons;
}

test {
    _ = @import("zfunc.zig");
}
