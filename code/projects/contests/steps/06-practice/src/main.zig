//! contests: practice for stage 1. Runs every reference solution once, so the step has something to show.

const std = @import("std");
const problems = @import("problems.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var xs = [_]i64{ 4, 1, 9, 1, 7, 4 };
    try out.print("values               {any}\n", .{xs});
    try out.print("longest run          {d}\n", .{problems.longestRun(&xs)});
    try out.print("smallest pair sum    {?d}\n", .{problems.smallestPairSum(&xs)});

    var a = xs;
    try out.print("pairs summing to 8   {d}\n", .{problems.pairsSummingTo(&a, 8)});
    var b = xs;
    try out.print("largest gap          {d}\n", .{problems.largestGap(&b)});
    var c = xs;
    try out.print("distinct values      {d}\n", .{problems.distinctCount(&c)});
    var d = xs;
    try out.print("3rd smallest         {?d}\n", .{problems.kthSmallest(&d, 3)});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

// The test build's root is this file, and the test runner replaces `main`, so the imports above are not
// analyzed on their own: without this block the reference solutions' tests are compiled out and `zig build test`
// passes by running nothing.
test {
    _ = @import("problems.zig");
}
