//! contests: practice for stage 9. Runs every reference solution once.

const std = @import("std");
const g = @import("geometry.zig");
const problems = @import("problems.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [2048]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const square = [_]g.Point{
        .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 0 }, .{ .x = 4, .y = 4 }, .{ .x = 0, .y = 4 },
    };
    const area = problems.polygonArea(&square);
    try out.print("area of a 4x4 square                   {d}\n", .{@divExact(area.doubled, 2)});

    const triangle = [_]g.Point{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 0, .y = 1 } };
    const tri = problems.polygonArea(&triangle);
    try out.print("area of a unit right triangle           {d}/2   (whole: {s})\n", .{
        tri.doubled, if (tri.whole) "yes" else "no",
    });

    const lattice = problems.latticePoints(&square);
    try out.print("integer points inside it / on it       {d} / {d}\n", .{ lattice.inside, lattice.boundary });

    try out.print("is (2,2) inside the square?            {s}\n", .{@tagName(problems.pointInPolygon(&square, .{ .x = 2, .y = 2 }))});

    const segments = [_][2]g.Point{
        .{ .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 4 } },
        .{ .{ .x = 0, .y = 4 }, .{ .x = 4, .y = 0 } },
    };
    try out.print("do those two segments touch?           {s}\n", .{if (problems.anyTouching(&segments)) "yes" else "no"});

    var points = [_]g.Point{
        .{ .x = 0, .y = 0 }, .{ .x = 6, .y = 0 }, .{ .x = 6, .y = 6 },
        .{ .x = 0, .y = 6 }, .{ .x = 3, .y = 3 },
    };
    var hull: [32]g.Point = undefined;
    const stats = problems.hullStats(&points, &hull);
    try out.print("hull of 5 points: {d} vertices, area {d}\n", .{ stats.vertices, @divExact(stats.doubled_area, 2) });
    try out.print("its squared diameter                    {d}\n", .{stats.diameter_squared});

    var pair = [_]g.Point{
        .{ .x = 0, .y = 0 }, .{ .x = 100, .y = 100 }, .{ .x = 50, .y = 50 }, .{ .x = 52, .y = 51 },
    };
    var scratch: [8]g.Point = undefined;
    try out.print("closest pair, squared                     {d}\n", .{problems.closest(&pair, &scratch)});

    try out.writeAll("\nThe tests are the problem statements. Run `zig build test` after each one you write.\n");
}

test {
    _ = @import("geometry.zig");
    _ = @import("side.zig");
    _ = @import("intersect.zig");
    _ = @import("hull.zig");
    _ = @import("sweep.zig");
    _ = @import("problems.zig");
}
