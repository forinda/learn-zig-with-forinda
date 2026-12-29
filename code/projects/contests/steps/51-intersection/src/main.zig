//! contests: do two segments cross?

const std = @import("std");
const g = @import("geometry.zig");
const intersect = @import("intersect.zig");

const Case = struct {
    name: []const u8,
    a1: g.Point,
    a2: g.Point,
    b1: g.Point,
    b2: g.Point,
};

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region cases
    {
        const cases = [_]Case{
            .{ .name = "a proper crossing", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 4, .y = 4 }, .b1 = .{ .x = 0, .y = 4 }, .b2 = .{ .x = 4, .y = 0 } },
            .{ .name = "touching at an endpoint", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 4, .y = 4 }, .b1 = .{ .x = 4, .y = 4 }, .b2 = .{ .x = 8, .y = 0 } },
            .{ .name = "an endpoint on the middle", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 4, .y = 4 }, .b1 = .{ .x = 2, .y = 2 }, .b2 = .{ .x = 6, .y = 0 } },
            .{ .name = "collinear, overlapping", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 4, .y = 4 }, .b1 = .{ .x = 2, .y = 2 }, .b2 = .{ .x = 6, .y = 6 } },
            .{ .name = "collinear, one point", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 4, .y = 4 }, .b1 = .{ .x = 4, .y = 4 }, .b2 = .{ .x = 8, .y = 8 } },
            .{ .name = "collinear, apart", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 2, .y = 2 }, .b1 = .{ .x = 4, .y = 4 }, .b2 = .{ .x = 6, .y = 6 } },
            .{ .name = "parallel, apart", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 4, .y = 0 }, .b1 = .{ .x = 0, .y = 1 }, .b2 = .{ .x = 4, .y = 1 } },
            .{ .name = "lines cross, segments short", .a1 = .{ .x = 0, .y = 0 }, .a2 = .{ .x = 1, .y = 1 }, .b1 = .{ .x = 0, .y = 4 }, .b2 = .{ .x = 4, .y = 0 } },
        };

        try out.writeAll("every way two segments can meet\n");
        try out.writeAll("                                  case   four signs   shared points\n");
        for (cases) |c| {
            const d1 = signOf(g.cross(c.b1, c.b2, c.a1));
            const d2 = signOf(g.cross(c.b1, c.b2, c.a2));
            const d3 = signOf(g.cross(c.a1, c.a2, c.b1));
            const d4 = signOf(g.cross(c.a1, c.a2, c.b2));
            const kind = intersect.kindOf(c.a1, c.a2, c.b1, c.b2);
            try out.print("  {s: >37}   {c}{c}{c}{c}         {s}\n", .{
                c.name,
                digit(d1), digit(d2), digit(d3), digit(d4),
                switch (kind) {
                    .none => "none",
                    .point => "one",
                    .overlap => "a whole stretch",
                },
            });
        }
        try out.writeAll("  The four signs are where each endpoint falls relative to the other segment.\n");
        try out.writeAll("  All four non-zero and the two pairs disagreeing is the clean case, and it is the\n");
        try out.writeAll("  first row only. Every other row has a zero, and a zero means the sign test alone\n");
        try out.writeAll("  cannot decide - the point is on the LINE, which does not say it is on the segment.\n");
        try out.writeAll("  And rows 7 and 8 are the other half of the lesson: all four signs non-zero, the\n");
        try out.writeAll("  pairs failing to disagree, and no meeting. Non-zero signs are not enough either.\n\n");
    }
    // #endregion cases

    // #region infinity
    // Why a bool is not always enough.
    {
        try out.writeAll("how many points two segments share\n");
        const a1 = g.Point{ .x = 0, .y = 0 };
        const a2 = g.Point{ .x = 4, .y = 4 };
        for ([_]Case{
            .{ .name = "crossing", .a1 = a1, .a2 = a2, .b1 = .{ .x = 0, .y = 4 }, .b2 = .{ .x = 4, .y = 0 } },
            .{ .name = "overlapping", .a1 = a1, .a2 = a2, .b1 = .{ .x = 1, .y = 1 }, .b2 = .{ .x = 3, .y = 3 } },
            .{ .name = "identical", .a1 = a1, .a2 = a2, .b1 = a1, .b2 = a2 },
        }) |c| {
            try out.print("  {s: >14}   {s}\n", .{
                c.name,
                switch (intersect.kindOf(c.a1, c.a2, c.b1, c.b2)) {
                    .none => "0",
                    .point => "1",
                    .overlap => "infinitely many",
                },
            });
        }
        try out.writeAll("  A problem asking how many points two segments share has three answers, and a\n");
        try out.writeAll("  function returning a bool has thrown the third one away before you read the\n");
        try out.writeAll("  statement. Deciding what the answer means is part of writing the predicate.\n\n");
    }
    // #endregion infinity

    // #region pairs
    // Counting intersecting pairs, which is the obvious O(n^2) and the reason step 53 exists.
    {
        try out.writeAll("counting intersecting pairs among random segments\n");
        try out.writeAll("      segments            pairs   intersecting            time\n");
        for ([_]usize{ 500, 1_000, 2_000, 4_000 }) |n| {
            const segments = try gpa.alloc([2]g.Point, n);
            defer gpa.free(segments);
            var rng = std.Random.DefaultPrng.init(77);
            const r = rng.random();
            for (segments) |*s| {
                const x = r.intRangeAtMost(i64, 0, 1000);
                const y = r.intRangeAtMost(i64, 0, 1000);
                s.* = .{
                    .{ .x = x, .y = y },
                    .{ .x = x + r.intRangeAtMost(i64, -40, 40), .y = y + r.intRangeAtMost(i64, -40, 40) },
                };
            }

            const started = std.Io.Clock.now(.awake, init.io);
            var count: usize = 0;
            for (0..n) |i| {
                for (i + 1..n) |j| {
                    if (intersect.intersects(segments[i][0], segments[i][1], segments[j][0], segments[j][1])) count += 1;
                }
            }
            const took = nanos(started, init.io);

            try out.print("  {d: >12}   {d: >14}   {d: >12}   {d: >10.1} ms\n", .{ n, n * (n - 1) / 2, count, took });
        }
        try out.writeAll("  Every pair tested, which is the honest thing to do when n is small. At 4000\n");
        try out.writeAll("  segments that is 8 million tests, and the time quadruples with n as it must.\n");
        try out.writeAll("  Step 53's sweep answers 'do ANY two cross' in O(n log n) - a different question,\n");
        try out.writeAll("  and noticing which one a problem asks is worth more than either algorithm.\n");
    }
    // #endregion pairs
}

fn signOf(c: i128) i8 {
    if (c > 0) return 1;
    if (c < 0) return -1;
    return 0;
}

fn digit(s: i8) u8 {
    return switch (s) {
        1 => '+',
        -1 => '-',
        else => '0',
    };
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("geometry.zig");
    _ = @import("side.zig");
    _ = @import("intersect.zig");
}
