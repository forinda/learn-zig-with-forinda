//! contests: practice for stage 7. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");
const counting = @import("counting.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const twelve = problems.divisorCountAndSum(12);
    try out.print("12 has {d} divisors adding to {d}\n", .{ twelve.count, twelve.sum });
    try out.print("numbers below 36 coprime to it     {d}\n", .{problems.coprimeCount(36)});
    try out.print("7^(10^18) mod 1000000007           {d}\n", .{problems.powerMod(7, 1_000_000_000_000_000_000, problems.p)});

    var fact: [201]u64 = undefined;
    var inv_fact: [201]u64 = undefined;
    counting.buildFactorials(200, problems.p, &fact, &inv_fact);
    try out.print("arrangements of mississippi        {d}\n", .{problems.arrangements(&[_]usize{ 1, 4, 4, 2 }, &fact, &inv_fact)});
    try out.print("routes across a 10x10 grid         {d}\n", .{problems.gridRoutes(10, 10, &fact, &inv_fact)});
    try out.print("smallest x: 2 mod 3, 3 mod 5, 2 mod 7   {?d}\n", .{problems.smallestWithRemainders(&[_]i64{ 2, 3, 2 }, &[_]i64{ 3, 5, 7 })});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

test {
    _ = @import("gcd.zig");
    _ = @import("modular.zig");
    _ = @import("counting.zig");
    _ = @import("sieve.zig");
    _ = @import("remainders.zig");
    _ = @import("problems.zig");
}
