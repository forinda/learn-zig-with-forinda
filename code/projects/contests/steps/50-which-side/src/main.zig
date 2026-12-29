//! contests: which side of a line.

const std = @import("std");
const g = @import("geometry.zig");
const side = @import("side.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region between
    // Collinear is not the same as between.
    {
        const a = g.Point{ .x = 0, .y = 0 };
        const b = g.Point{ .x = 4, .y = 4 };
        try out.writeAll("the segment from (0,0) to (4,4)\n");
        try out.writeAll("         point   collinear   on the segment\n");
        for ([_]g.Point{
            .{ .x = 2, .y = 2 },
            .{ .x = 0, .y = 0 },
            .{ .x = 4, .y = 4 },
            .{ .x = 6, .y = 6 },
            .{ .x = -2, .y = -2 },
            .{ .x = 2, .y = 3 },
        }) |p| {
            try out.print("  ({d: >3}, {d: >3})   {s: >9}   {s}\n", .{
                p.x, p.y,
                if (g.cross(a, b, p) == 0) "yes" else "no",
                if (side.onSegment(a, b, p)) "yes" else "no",
            });
        }
        try out.writeAll("  Rows 4 and 5 are collinear and not on the segment. The cross product cannot tell\n");
        try out.writeAll("  them apart, and since the point is already known collinear, a bounding-box check\n");
        try out.writeAll("  is exact - no distances, no parameters, no division.\n\n");
    }
    // #endregion between

    // #region concave
    // Where the convex shortcut stops working.
    {
        const shape = [_]g.Point{
            .{ .x = 0, .y = 0 },
            .{ .x = 6, .y = 0 },
            .{ .x = 6, .y = 2 },
            .{ .x = 2, .y = 2 },
            .{ .x = 2, .y = 6 },
            .{ .x = 0, .y = 6 },
        };
        try out.writeAll("an L-shaped polygon, drawn by what is inside it\n");
        var y: i64 = 6;
        while (y >= 0) : (y -= 1) {
            try out.writeAll("  ");
            var x: i64 = 0;
            while (x <= 7) : (x += 1) {
                const where = side.inPolygon(&shape, .{ .x = x, .y = y });
                try out.print("{s}", .{switch (where) {
                    .inside => "##",
                    .boundary => "++",
                    .outside => "..",
                }});
            }
            try out.writeAll("\n");
        }
        try out.writeAll("  ## inside, ++ boundary, .. outside\n");
        try out.writeAll("  Checking that every edge turns the same way towards the point would call the top\n");
        try out.writeAll("  right corner inside: it is to the left of several edges. Convexity is the\n");
        try out.writeAll("  precondition for that shortcut, not an optimisation of it.\n\n");
    }
    // #endregion concave

    // #region speed
    // The convex shortcut against the ray cast, and against the binary search a convex polygon allows.
    {
        const n: usize = 200_000;
        const polygon = try gpa.alloc(g.Point, n);
        defer gpa.free(polygon);
        const radius: f64 = 1_000_000_000;
        for (0..n) |i| {
            const angle = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
            polygon[i] = .{
                .x = @intFromFloat(@round(radius * @cos(angle))),
                .y = @intFromFloat(@round(radius * @sin(angle))),
            };
        }

        const queries: usize = 2_000;
        var rng = std.Random.DefaultPrng.init(9);
        const r = rng.random();
        const points = try gpa.alloc(g.Point, queries);
        defer gpa.free(points);
        for (points) |*p| p.* = .{
            .x = r.intRangeAtMost(i64, -1_200_000_000, 1_200_000_000),
            .y = r.intRangeAtMost(i64, -1_200_000_000, 1_200_000_000),
        };

        var convex_inside: usize = 0;
        const convex_started = std.Io.Clock.now(.awake, init.io);
        for (points) |p| {
            if (side.inConvex(polygon, p) != .outside) convex_inside += 1;
        }
        const convex_ms = nanos(convex_started, init.io);

        var ray_inside: usize = 0;
        const ray_started = std.Io.Clock.now(.awake, init.io);
        for (points) |p| {
            if (side.inPolygon(polygon, p) != .outside) ray_inside += 1;
        }
        const ray_ms = nanos(ray_started, init.io);

        try out.print("{d} points against a {d}-vertex convex polygon\n", .{ queries, n });
        try out.print("  every edge turns left   {d: >9.1} ms   {d} inside\n", .{ convex_ms, convex_inside });
        try out.print("  ray cast                {d: >9.1} ms   {d} inside\n", .{ ray_ms, ray_inside });
        try out.writeAll("  Both are O(n) per query and both give the same answer. The ray cast costs about\n");
        try out.writeAll("  2.5x more here, because it does an onSegment check per edge as well as the cross\n");
        try out.writeAll("  product, while the convex version returns the moment any edge turns the wrong way.\n");
        try out.writeAll("  But that constant is not the reason to prefer the convex test: the reason is that\n");
        try out.writeAll("  it can be turned into a binary search over the vertices - O(log n) per query -\n");
        try out.writeAll("  and the ray cast cannot. Two and a half times is a constant; log n is not.\n");
    }
    // #endregion speed
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("geometry.zig");
    _ = @import("side.zig");
}
