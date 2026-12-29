//! contests: the cross product.

const std = @import("std");
const g = @import("geometry.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region sign
    {
        const o = g.Point{ .x = 0, .y = 0 };
        const a = g.Point{ .x = 4, .y = 0 };
        try out.writeAll("the turn from (0,0) to (4,0) to each point\n");
        try out.writeAll("         point        cross   turn\n");
        for ([_]g.Point{
            .{ .x = 8, .y = 3 },
            .{ .x = 8, .y = 0 },
            .{ .x = 8, .y = -3 },
            .{ .x = 2, .y = 0 },
            .{ .x = -4, .y = 0 },
        }) |b| {
            try out.print("  ({d: >3}, {d: >3})   {d: >10}   {s}\n", .{
                b.x, b.y, @as(i64, @intCast(g.cross(o, a, b))), @tagName(g.turn(o, a, b)),
            });
        }
        try out.writeAll("  The sign is the answer to which side. The magnitude is twice the triangle's area,\n");
        try out.writeAll("  so one number answers two questions, and almost everything in this stage is it.\n");
        try out.writeAll("  Note the last two: both are straight, including the one BEHIND the start. The\n");
        try out.writeAll("  cross product says collinear, not between - which is a distinction step 51 needs.\n\n");
    }
    // #endregion sign

    // #region overflow
    // Why the result is an i128.
    {
        const big: i64 = 2_000_000_000;
        const o = g.Point{ .x = -big, .y = -big };
        const a = g.Point{ .x = big, .y = -big };
        const b = g.Point{ .x = big, .y = big };

        const exact = g.cross(o, a, b);

        // The same arithmetic in i64, which is what you get by not thinking about it.
        const ax: i64 = a.x - o.x;
        const by: i64 = b.y - o.y;
        const ay: i64 = a.y - o.y;
        const bx: i64 = b.x - o.x;
        const wrapped: i64 = ax *% by -% ay *% bx;

        try out.print("cross product with coordinates at {d}\n", .{big});
        try out.print("  in i128   {d}\n", .{exact});
        try out.print("  in i64    {d}\n", .{wrapped});
        try out.print("  i64 maximum is {d}, and the true answer is {d:.1}x that\n", .{
            @as(i64, std.math.maxInt(i64)),
            @as(f64, @floatFromInt(exact)) / @as(f64, @floatFromInt(std.math.maxInt(i64))),
        });
        try out.writeAll("  The i64 version does not merely lose precision: it reports the wrong SIGN, so\n");
        try out.writeAll("  every question built on it - which side, does it cross, is it on the hull -\n");
        try out.writeAll("  answers backwards. Coordinates to 10^9 are routine, so this is not a corner case.\n\n");
    }
    // #endregion overflow

    // #region floats
    // Where floating point stops being exact, measured rather than asserted.
    {
        try out.writeAll("a point one unit off the line y = x, tested two ways\n");
        try out.writeAll("     scale                  exact                       in f64   f64 verdict\n");

        for ([_]i64{ 1_000_000_000, 1_000_000_000_000, 1_000_000_000_000_000, 10_000_000_000_000_000 }) |scale| {
            const o = g.Point{ .x = 0, .y = 0 };
            const a = g.Point{ .x = scale, .y = scale };
            const b = g.Point{ .x = 3 * scale, .y = 3 * scale + 1 };

            const exact = g.cross(o, a, b);
            const ax: f64 = @floatFromInt(a.x);
            const ay: f64 = @floatFromInt(a.y);
            const bx: f64 = @floatFromInt(b.x);
            const by: f64 = @floatFromInt(b.y);
            const approx = ax * by - ay * bx;

            try out.print("  {e: >8.0}   {d: >20}   {d: >26.0}   {s}\n", .{
                @as(f64, @floatFromInt(scale)),
                @as(i64, @intCast(exact)),
                approx,
                if (approx == 0) "on the line (WRONG)" else "off the line",
            });
        }
        try out.writeAll("  Every point here is off the line by exactly 1, and the exact column says 'off'\n");
        try out.writeAll("  every time. Read the f64 column carefully, because it is not a simple failure:\n");
        try out.writeAll("  at 10^9 it is exactly right, at 10^12 and 10^15 the VALUE is wrong while the sign\n");
        try out.writeAll("  survives, and at 10^16 it collapses to zero and reports a point on the line.\n");
        try out.writeAll("\n");
        try out.writeAll("  So the honest claim is not that f64 fails at contest coordinates - for a single\n");
        try out.writeAll("  cross product at 10^9 it does not. It is that f64 has a limit you would have to\n");
        try out.writeAll("  find and check, it is already returning wrong magnitudes three orders before the\n");
        try out.writeAll("  sign goes, and anything that accumulates - a shoelace sum over many vertices -\n");
        try out.writeAll("  loses it far sooner. Exact arithmetic costs one widening and needs no limit.\n");
    }
    // #endregion floats
}

test {
    _ = @import("geometry.zig");
}
