//! neuro: a neural network from nothing. Step 7: tables, and the parts of pandas that looking at data needs.

const std = @import("std");
const table = @import("table.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    // #region demo
    const results: table.Table = try .parse(arena, @embedFile("results.csv"));
    const watts = try results.numbers("watts");
    const s = try table.summary(arena, watts);
    try out.print("watts: {d} values, mean {d:.1}, spread {d:.1}, min {d}, median {d}, max {d}\n\n", .{
        s.count, s.mean, s.spread, s.min, s.median, s.max,
    });

    const hard = try results.take(arena, try table.where(arena, watts, .gt, 300));
    try out.print("above 300 W, strongest first\n{f}\n", .{
        try hard.take(arena, try table.descending(arena, try hard.numbers("watts"))),
    });

    try out.writeAll("mean watts by team\n");
    const teams = try table.groupBy(arena, try results.text("team"), watts);
    for (teams.keys(), teams.values()) |team, g| try out.print("{s:<9}{d:.1} from {d} rows\n", .{ team, g.mean(), g.count });
    // #endregion demo
}

test {
    _ = table;
    _ = @import("net.zig");
    _ = @import("probability.zig");
    _ = @import("layer.zig");
    _ = @import("matrix.zig");
}
