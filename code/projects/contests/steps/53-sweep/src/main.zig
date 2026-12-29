//! contests: a sweep.

const std = @import("std");
const g = @import("geometry.zig");
const sweep = @import("sweep.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region closest
    // The closest pair: the sweep against every pair.
    {
        try out.writeAll("the closest pair of random points\n");
        try out.writeAll("        points            sweep      every pair      closest (squared)\n");
        for ([_]usize{ 2_000, 8_000, 32_000, 128_000 }) |n| {
            const points = try gpa.alloc(g.Point, n);
            defer gpa.free(points);
            const copy = try gpa.alloc(g.Point, n);
            defer gpa.free(copy);
            const scratch = try gpa.alloc(g.Point, n);
            defer gpa.free(scratch);

            var rng = std.Random.DefaultPrng.init(404);
            const r = rng.random();
            for (points) |*p| p.* = .{
                .x = r.intRangeAtMost(i64, 0, 1_000_000_000),
                .y = r.intRangeAtMost(i64, 0, 1_000_000_000),
            };
            @memcpy(copy, points);

            const fast_started = std.Io.Clock.now(.awake, init.io);
            const fast = sweep.closestPair(points, scratch);
            const fast_ms = nanos(fast_started, init.io);

            var slow: i128 = std.math.maxInt(i128);
            var slow_ms: f64 = -1;
            if (n <= 32_000) {
                const slow_started = std.Io.Clock.now(.awake, init.io);
                for (0..n) |i| {
                    for (i + 1..n) |j| slow = @min(slow, g.squaredDistance(copy[i], copy[j]));
                }
                slow_ms = nanos(slow_started, init.io);
            }

            if (slow_ms >= 0) {
                try out.print("  {d: >12}   {d: >12.2} ms  {d: >12.1} ms   {d: >20}   same: {s}\n", .{
                    n, fast_ms, slow_ms, @as(u64, @intCast(fast)), if (fast == slow) "yes" else "NO",
                });
            } else {
                try out.print("  {d: >12}   {d: >12.2} ms  {s: >15}   {d: >20}\n", .{
                    n, fast_ms, "too slow", @as(u64, @intCast(fast)),
                });
            }
        }
        try out.writeAll("  The sweep keeps only the points within the current best distance of the line.\n\n");
    }
    // #endregion closest

    // #region six
    // The claim the whole algorithm rests on, counted.
    {
        try out.writeAll("how many points a new point actually compares against\n");
        try out.writeAll("        points   worst for any one point   average\n");
        for ([_]usize{ 1_000, 10_000, 100_000, 1_000_000 }) |n| {
            const points = try gpa.alloc(g.Point, n);
            defer gpa.free(points);
            const scratch = try gpa.alloc(g.Point, n);
            defer gpa.free(scratch);

            var rng = std.Random.DefaultPrng.init(606);
            const r = rng.random();
            for (points) |*p| p.* = .{
                .x = r.intRangeAtMost(i64, 0, 1_000_000_000),
                .y = r.intRangeAtMost(i64, 0, 1_000_000_000),
            };

            const stats = countComparisons(points, scratch);
            try out.print("  {d: >12}   {d: >23}   {d: >7.2}\n", .{ n, stats.worst, stats.average });
        }
        try out.writeAll("  Every active point is at least d from every other, and they all lie in a strip of\n");
        try out.writeAll("  width d and height 2d. A box d by 2d holds at most 6 points pairwise d apart, so\n");
        try out.writeAll("  the per-point work is bounded by a constant rather than by n.\n");
        try out.writeAll("  Measured, the numbers are far below that bound: the worst any single point sees\n");
        try out.writeAll("  is one or two, and the average rounds to zero. The reason is that on random\n");
        try out.writeAll("  points the best distance collapses within the first few hundred points, after\n");
        try out.writeAll("  which the strip is so thin that it is usually empty. The bound of 6 is what makes\n");
        try out.writeAll("  the algorithm provably linear per point; it is not what the algorithm does.\n\n");
    }
    // #endregion six

    // #region crossing
    // Do any two segments touch: a different question from how many pairs do.
    {
        try out.writeAll("do any two of these axis-aligned segments touch?\n");
        try out.writeAll("      segments            sweep      every pair   agree\n");
        for ([_]usize{ 1_000, 4_000, 16_000 }) |n| {
            const segments = try gpa.alloc([2]g.Point, n);
            defer gpa.free(segments);
            const events = try gpa.alloc(sweep.Event, 2 * n);
            defer gpa.free(events);
            const open = try gpa.alloc(usize, 2 * n);
            defer gpa.free(open);

            var rng = std.Random.DefaultPrng.init(808);
            const r = rng.random();
            // A wide spread, so most runs find nothing and the sweep has to do the whole pass.
            for (segments) |*s| {
                const x = r.intRangeAtMost(i64, 0, 10_000_000);
                const y = r.intRangeAtMost(i64, 0, 10_000_000);
                const len = r.intRangeAtMost(i64, 1, 50);
                if (r.boolean()) {
                    s.* = .{ .{ .x = x, .y = y }, .{ .x = x + len, .y = y } };
                } else {
                    s.* = .{ .{ .x = x, .y = y }, .{ .x = x, .y = y + len } };
                }
            }

            const fast_started = std.Io.Clock.now(.awake, init.io);
            const fast = sweep.anyCrossing(segments, events, open);
            const fast_ms = nanos(fast_started, init.io);

            const intersect = @import("intersect.zig");
            const slow_started = std.Io.Clock.now(.awake, init.io);
            var slow = false;
            outer: for (0..n) |i| {
                for (i + 1..n) |j| {
                    if (intersect.intersects(segments[i][0], segments[i][1], segments[j][0], segments[j][1])) {
                        slow = true;
                        break :outer;
                    }
                }
            }
            const slow_ms = nanos(slow_started, init.io);

            try out.print("  {d: >12}   {d: >12.2} ms  {d: >12.1} ms   {s}\n", .{
                n, fast_ms, slow_ms, if ((fast != null) == slow) "yes" else "no",
            });
        }
        try out.writeAll("  'Do any two cross' and 'how many pairs cross' are different questions, and only\n");
        try out.writeAll("  the first has a sweep answer - the second has at most n^2 pairs to report and no\n");
        try out.writeAll("  algorithm can beat that when they all cross. Noticing which one a problem asks\n");
        try out.writeAll("  is worth more than either algorithm.\n");
    }
    // #endregion crossing
}

/// The sweep, instrumented: the worst and average number of comparisons per point.
fn countComparisons(points: []g.Point, scratch: []g.Point) struct { worst: usize, average: f64 } {
    const n = points.len;
    std.mem.sort(g.Point, points, {}, struct {
        fn f(_: void, a: g.Point, b: g.Point) bool {
            if (a.x != b.x) return a.x < b.x;
            return a.y < b.y;
        }
    }.f);

    var best: i128 = g.squaredDistance(points[0], points[1]);
    var active: std.ArrayList(g.Point) = .empty;
    defer active.deinit(std.heap.page_allocator);
    _ = scratch;

    var worst: usize = 0;
    var total: u64 = 0;
    var left: usize = 0;

    for (points, 0..) |p, i| {
        while (left < i) {
            const dx: i128 = p.x - points[left].x;
            if (dx * dx <= best) break;
            for (active.items, 0..) |q, k| {
                if (q.x == points[left].x and q.y == points[left].y) {
                    _ = active.orderedRemove(k);
                    break;
                }
            }
            left += 1;
        }

        var comparisons: usize = 0;
        const limit = isqrt(best);
        for (active.items) |q| {
            const dy: i128 = q.y - p.y;
            if (dy > limit or dy < -limit) continue;
            comparisons += 1;
            const d = g.squaredDistance(q, p);
            if (d < best) best = d;
        }
        worst = @max(worst, comparisons);
        total += comparisons;

        active.append(std.heap.page_allocator, p) catch unreachable;
    }
    return .{ .worst = worst, .average = @as(f64, @floatFromInt(total)) / @as(f64, @floatFromInt(n)) };
}

fn isqrt(squared: i128) i64 {
    if (squared <= 0) return 0;
    if (squared >= std.math.maxInt(i64)) return std.math.maxInt(i64);
    var r: i64 = @intFromFloat(@sqrt(@as(f64, @floatFromInt(squared))));
    while (@as(i128, r) * @as(i128, r) < squared) r += 1;
    return r;
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("geometry.zig");
    _ = @import("side.zig");
    _ = @import("intersect.zig");
    _ = @import("hull.zig");
    _ = @import("sweep.zig");
}
