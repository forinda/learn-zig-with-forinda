//! contests: practice for stage 6. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var coin_table: [13]u32 = undefined;
    try out.print("fewest coins for 6 of 1,3,4     {?d}\n", .{problems.fewestCoins(&[_]u32{ 1, 3, 4 }, 6, &coin_table)});
    try out.print("ways to climb 5 stairs          {d}\n", .{problems.climbWays(5, 1_000_000_007)});

    var prev: [8]u32 = undefined;
    var curr: [8]u32 = undefined;
    try out.print("longest common subsequence      {d}\n", .{problems.longestCommon("AGGTAB", "GXTXAYB", &prev, &curr)});

    var table: [16]u32 = undefined;
    try out.print("inserts to make abcd a palindrome {d}\n", .{problems.fewestInserts("abcd", &table)});

    var bits: [64]u64 = undefined;
    const splits = problems.canSplitEvenly(&[_]u32{ 1, 5, 11, 5 }, &bits);
    try out.print("1 5 11 5 splits evenly          {s}\n", .{if (splits) "yes" else "no"});

    try out.print("numbers to 10^18 with digits summing to 50   {d}\n", .{problems.countDigitSum(1_000_000_000_000_000_000, 50)});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

test {
    _ = @import("knapsack.zig");
    _ = @import("lis.zig");
    _ = @import("interval.zig");
    _ = @import("problems.zig");
}
