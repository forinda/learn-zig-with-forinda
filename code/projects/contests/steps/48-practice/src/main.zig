//! contests: practice for stage 8. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var doubled: [128]u8 = undefined;
    var joined: [256]u8 = undefined;
    var border: [256]usize = undefined;
    var found: [256]usize = undefined;
    var sa: [256]u32 = undefined;
    var rank: [256]i32 = undefined;
    var next_rank: [256]i32 = undefined;
    var rank_of: [256]u32 = undefined;
    var lcp: [256]u32 = undefined;
    var queue: [256]usize = undefined;

    try out.print("cdeab is a rotation of abcde          {s}\n", .{
        if (problems.isRotation("abcde", "cdeab", &doubled, &border, &found)) "yes" else "no",
    });

    const count = problems.allBorders("abacaba", &border, &found);
    try out.writeAll("borders of abacaba                    ");
    for (found[0..count]) |len| try out.print("{d} ", .{len});
    try out.writeAll("\n");

    try out.print("characters to add to abcd              {d}\n", .{problems.addsToPalindrome("abcd", &joined, &border)});
    try out.print("longest shared by banana and ananas    {d}\n", .{
        problems.longestShared("banana", "ananas", &joined, &sa, &rank, &next_rank, &rank_of, &lcp),
    });
    try out.print("distinct substrings of banana          {d}\n", .{
        problems.countDistinct("banana", &sa, &rank, &next_rank, &rank_of, &lcp),
    });
    try out.print("longest appearing twice in banana      {d}\n", .{
        problems.longestAppearingTimes("banana", 2, &sa, &rank, &next_rank, &rank_of, &lcp, &queue),
    });

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

test {
    _ = @import("hashing.zig");
    _ = @import("borders.zig");
    _ = @import("zfunc.zig");
    _ = @import("suffix.zig");
    _ = @import("repeats.zig");
    _ = @import("problems.zig");
}
