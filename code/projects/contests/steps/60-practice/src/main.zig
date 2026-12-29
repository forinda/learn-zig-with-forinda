//! contests: practice for stage 10. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var deadlines = [_]u64{ 1, 1, 1, 3, 3 };
    try out.print("unit jobs done by their deadlines        {d}\n", .{problems.mostJobsByDeadline(&deadlines)});

    var weights = [_]u64{ 50, 50, 70, 80 };
    try out.print("boats for 50 50 70 80, limit 100         {d}\n", .{problems.fewestBoats(&weights, 100)});

    var intervals = [_][2]i64{ .{ 1, 10 }, .{ 1, 3 }, .{ 3, 5 }, .{ 5, 7 } };
    try out.print("non-overlapping intervals                {d}\n", .{problems.mostIntervals(&intervals)});

    try out.print("Nim with 10^9 and 10^9-1 stones          {s}\n", .{
        if (problems.nimWinner(&[_]u64{ 1_000_000_000, 999_999_999 })) "first player wins" else "first player loses",
    });

    try out.print("staircase Nim, stairs 0 3 99             {s}\n", .{
        if (problems.staircaseWins(&[_]u64{ 0, 3, 99 })) "first player wins" else "first player loses",
    });
    try out.print("  the same with stair 1 emptied           {s}\n", .{
        if (problems.staircaseWins(&[_]u64{ 0, 0, 99 })) "first player wins" else "first player loses",
    });

    try out.print("take 1, 2 or 3 from piles of 10^18        {s}\n", .{
        if (problems.limitedTakeWins(&[_]u64{ 1_000_000_000_000_000_000, 999_999_999_999_999_999 })) "first player wins" else "first player loses",
    });

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

test {
    _ = @import("exchange.zig");
    _ = @import("nim.zig");
    _ = @import("positions.zig");
    _ = @import("grundy.zig");
    _ = @import("problems.zig");
}
