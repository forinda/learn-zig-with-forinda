//! contests: practice for stage 3. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");
const Fenwick = @import("fenwick.zig").Fenwick;

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const xs = [_]i64{ 3, 1, 4, 1, 5 };
    var prefix: [6]i64 = undefined;
    try out.print("values                  {any}\n", .{xs});
    problems.buildPrefix(&xs, &prefix);
    try out.print("sum of [1, 4)           {d}\n", .{problems.staticRangeSum(&prefix, 1, 4)});
    try out.print("smallest in [1, 4)      {d}\n", .{problems.staticRangeMin(&xs, 1, 4)});
    try out.print("inversions              {d}\n", .{problems.countInversionsBrute(&xs)});

    var tree: [6]i64 = undefined;
    const f = Fenwick.init(&tree);
    f.fill(&xs);
    try out.print("first prefix >= 8       {?d}\n", .{problems.firstPrefixAtLeast(f, 8)});

    var sums: [20]i64 = undefined;
    var pending: [20]i64 = undefined;
    const adds = [_][3]i64{.{ 1, 4, 10 }};
    const queries = [_][2]usize{.{ 0, 5 }};
    var answers: [1]i64 = undefined;
    problems.rangeAddRangeSum(&xs, &sums, &pending, &adds, &queries, &answers);
    try out.print("after +10 on [1, 4)     total {d}\n", .{answers[0]});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

// The test build's root is this file, and the test runner replaces `main`, so the imports above are not
// analyzed on their own: without this block the reference solutions' tests are compiled out and `zig build test`
// passes by running nothing.
test {
    _ = @import("fenwick.zig");
    _ = @import("lazy.zig");
    _ = @import("problems.zig");
}
