//! contests: practice for stage 5. Runs every reference solution once.

const std = @import("std");
const problems = @import("problems.zig");
const flow = @import("flow.zig");
const matching = @import("matching.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    var to: [60]u32 = undefined;
    var capacity: [60]i64 = undefined;
    var original: [60]i64 = undefined;
    var head: [16]i32 = undefined;
    var next: [60]i32 = undefined;
    var came: [16]i32 = undefined;
    var queue: [16]u32 = undefined;
    var near: [16]bool = undefined;

    var net = flow.Network.init(&to, &capacity, head[0..4], &next);
    net.add(0, 1, 3);
    net.add(0, 2, 2);
    net.add(1, 3, 2);
    net.add(2, 3, 3);
    @memcpy(original[0..net.len], capacity[0..net.len]);
    const one = problems.flowAndCut(net, &original, 0, 3, came[0..4], queue[0..4], near[0..4]);
    try out.print("flow and cut               {d} and {d}\n", .{ one.flow, one.cut });

    var to2: [20]u32 = undefined;
    var cap2: [20]i64 = undefined;
    var head2: [4]i32 = undefined;
    var next2: [20]i32 = undefined;
    var net2 = flow.Network.init(&to2, &cap2, &head2, &next2);
    net2.add(0, 1, 1);
    net2.add(1, 3, 1);
    net2.add(0, 2, 1);
    net2.add(2, 3, 1);
    net2.add(0, 3, 1);
    try out.print("routes sharing no edge     {d}\n", .{problems.edgeDisjointRoutes(net2, 0, 3, came[0..4], queue[0..4])});

    var starts = [_]u32{ 0, 2, 3, 4 };
    var cols = [_]u32{ 0, 1, 1, 2 };
    const pairs = matching.Pairs{ .starts = &starts, .rights = &cols };
    var taken_by: [3]i32 = undefined;
    var tried: [3]bool = undefined;
    try out.print("pieces placed              {d}\n", .{problems.placePieces(pairs, 3, 3, &taken_by, &tried)});
    var cover_rows: [3]bool = undefined;
    var cover_cols: [3]bool = undefined;
    try out.print("lines needed               {d}\n", .{problems.fewestLines(pairs, 3, 3, &taken_by, &tried, &cover_rows, &cover_cols)});

    var to3: [80]u32 = undefined;
    var cap3: [80]i64 = undefined;
    var head3: [8]i32 = undefined;
    var next3: [80]i32 = undefined;
    var net3 = flow.Network.init(&to3, &cap3, &head3, &next3);
    const work = [_]i64{ 2, 2 };
    const due = [_]u32{ 4, 4 };
    problems.buildSchedule(&net3, &work, &due, 4);
    const fits = problems.allJobsFit(net3, &work, 4, came[0..8], queue[0..8]);
    try out.print("jobs fit their deadlines   {s}\n", .{if (fits) "yes" else "no"});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

test {
    _ = @import("flow.zig");
    _ = @import("karp.zig");
    _ = @import("cut.zig");
    _ = @import("matching.zig");
    _ = @import("model.zig");
    _ = @import("problems.zig");
}
