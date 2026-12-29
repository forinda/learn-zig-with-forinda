//! contests: the convex hull.

const std = @import("std");
const g = @import("geometry.zig");
const hull_mod = @import("hull.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region drawn
    {
        var points = [_]g.Point{
            .{ .x = 0, .y = 0 },  .{ .x = 12, .y = 1 }, .{ .x = 10, .y = 8 },
            .{ .x = 2, .y = 9 },  .{ .x = 5, .y = 4 },  .{ .x = 7, .y = 3 },
            .{ .x = 4, .y = 6 },  .{ .x = 8, .y = 6 },  .{ .x = 6, .y = 1 },
            .{ .x = 3, .y = 2 },
        };
        var hull: [32]g.Point = undefined;
        const m = hull_mod.build(&points, &hull);

        try out.print("the hull of 10 points: {d} vertices\n", .{m});
        var y: i64 = 9;
        while (y >= 0) : (y -= 1) {
            try out.writeAll("  ");
            var x: i64 = 0;
            while (x <= 12) : (x += 1) {
                var mark: u8 = '.';
                for (points) |p| {
                    if (p.x == x and p.y == y) mark = 'o';
                }
                for (hull[0..m]) |p| {
                    if (p.x == x and p.y == y) mark = '#';
                }
                try out.print("{c} ", .{mark});
            }
            try out.writeAll("\n");
        }
        try out.writeAll("  # on the hull, o inside it\n");
        try out.print("  the hull encloses an area of {d}\n", .{@divExact(g.doubleArea(hull[0..m]), 2)});
        try out.writeAll("  Picture a rubber band snapped around pins. The hull is which pins it touches.\n\n");
    }
    // #endregion drawn

    // #region collinear
    // The single line that decides what a hull is.
    {
        var points = [_]g.Point{
            .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 2, .y = 0 },
            .{ .x = 3, .y = 0 }, .{ .x = 3, .y = 3 }, .{ .x = 0, .y = 3 },
        };
        var kept = points;
        var hull: [32]g.Point = undefined;
        const m = hull_mod.build(&points, &hull);
        const m_kept = hull_mod.buildKeepingCollinear(&kept, &hull);

        try out.writeAll("four points along the bottom edge of a square\n");
        try out.print("  hull vertices with <= 0 (collinear excluded):   {d}\n", .{m});
        try out.print("  hull vertices with <  0 (collinear kept):       {d}\n", .{m_kept});
        try out.writeAll("  Both are right answers to different questions - 'the vertices of the hull'\n");
        try out.writeAll("  against 'every input point on its boundary'. A problem means one of them, and\n");
        try out.writeAll("  this single comparison is what decides which. It is also where most wrong hulls\n");
        try out.writeAll("  come from, because either choice passes any test whose points are in general\n");
        try out.writeAll("  position - which random points nearly always are.\n\n");
    }
    // #endregion collinear

    // #region speed
    // Building a hull at size, and the shape of the answer.
    {
        try out.writeAll("hulls of random points in a square\n");
        try out.writeAll("        points   hull vertices       time   of which sorting   expected ~ c*log(n)\n");
        for ([_]usize{ 10_000, 100_000, 1_000_000, 4_000_000 }) |n| {
            const points = try gpa.alloc(g.Point, n);
            defer gpa.free(points);
            const hull = try gpa.alloc(g.Point, 2 * n);
            defer gpa.free(hull);

            var rng = std.Random.DefaultPrng.init(555);
            const r = rng.random();
            for (points) |*p| p.* = .{
                .x = r.intRangeAtMost(i64, -1_000_000_000, 1_000_000_000),
                .y = r.intRangeAtMost(i64, -1_000_000_000, 1_000_000_000),
            };

            const started = std.Io.Clock.now(.awake, init.io);
            const m = hull_mod.build(points, hull);
            const took = nanos(started, init.io);

            // The points are now sorted, so shuffle before timing the sort alone.
            for (0..n) |i| {
                const j = r.intRangeLessThan(usize, 0, n);
                const tmp = points[i];
                points[i] = points[j];
                points[j] = tmp;
            }
            const sort_started = std.Io.Clock.now(.awake, init.io);
            hull_mod.sortOnly(points);
            const sort_ms = nanos(sort_started, init.io);

            try out.print("  {d: >12}   {d: >13}   {d: >7.0} ms   {d: >15.0}%   {d: >19.0}\n", .{
                n, m, took, 100 * sort_ms / took, 2.7 * @log(@as(f64, @floatFromInt(n))),
            });
        }
        try out.writeAll("  The hull of n random points in a square has about O(log n) vertices, so four\n");
        try out.writeAll("  million points give a hull of a few dozen - and the prediction column tracks it.\n");
        try out.writeAll("  The sorting share is measured, not assumed: the sweep is linear and the sort is\n");
        try out.writeAll("  not, so a problem whose points arrive sorted is a genuinely different problem.\n\n");
    }
    // #endregion speed

    // #region diameter
    // The farthest pair, which the hull makes cheap.
    {
        try out.writeAll("the farthest pair of points\n");
        try out.writeAll("        points   rotating calipers      every pair\n");
        for ([_]usize{ 2_000, 8_000, 32_000 }) |n| {
            const points = try gpa.alloc(g.Point, n);
            defer gpa.free(points);
            const copy = try gpa.alloc(g.Point, n);
            defer gpa.free(copy);
            const hull = try gpa.alloc(g.Point, 2 * n);
            defer gpa.free(hull);

            var rng = std.Random.DefaultPrng.init(31);
            const r = rng.random();
            for (points) |*p| p.* = .{
                .x = r.intRangeAtMost(i64, -1_000_000, 1_000_000),
                .y = r.intRangeAtMost(i64, -1_000_000, 1_000_000),
            };
            @memcpy(copy, points);

            const fast_started = std.Io.Clock.now(.awake, init.io);
            const fast = hull_mod.diameterSquared(points, hull);
            const fast_ms = nanos(fast_started, init.io);

            const slow_started = std.Io.Clock.now(.awake, init.io);
            var slow: i128 = 0;
            for (0..n) |i| {
                for (i + 1..n) |j| slow = @max(slow, g.squaredDistance(copy[i], copy[j]));
            }
            const slow_ms = nanos(slow_started, init.io);

            try out.print("  {d: >12}   {d: >15.2} ms  {d: >11.1} ms   same: {s}\n", .{
                n, fast_ms, slow_ms, if (fast == slow) "yes" else "NO",
            });
        }
        try out.writeAll("  The farthest pair is always two hull vertices, so the hull does most of the work\n");
        try out.writeAll("  and the calipers walk it once. Squared distances throughout, so no square root\n");
        try out.writeAll("  and nothing approximate - the comparison driving the calipers is a cross product.\n");
    }
    // #endregion diameter
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("geometry.zig");
    _ = @import("hull.zig");
}
