//! ai: artificial intelligence from the ground up. Step 4: many slopes at once, and the way downhill.
//! `zig build run` prints numbers. `zig build run -- slices`, `around` and `valley` move until you press Ctrl+C.

const std = @import("std");
const gradient = @import("gradient.zig");
const Point = gradient.Point;
const Plot = @import("plot.zig").Plot;

/// A character is twice as high as it's wide, so this window doesn't squeeze what's in it.
const window: @import("plot.zig").Window = .{ .left = -6, .right = 6 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, slices, around, valley };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("slices, around or valley\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    switch (mode) {
        .all => try all(out),
        .slices => try slices(init.io, out),
        .around => try around(init.io, out),
        .valley => try valley(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region table
    try out.writeAll("x^2 + xy + 2y^2       by rules        measured\n");
    for ([_]Point{ .{ 2, 1 }, .{ -3, 1 }, .{ 0, 0 } }) |p| {
        const rules = gradient.gradient(gradient.bowl, p);
        const measured = gradient.measured(gradient.bowl, p, 1e-5);
        try out.print("at {d:>2}, {d}         {d:>6.2} {d:>6.2}   {d:>6.2} {d:>6.2}\n", .{ p[0], p[1], rules[0], rules[1], tidy(measured[0]), tidy(measured[1]) });
    }
    // #endregion table

    // #region directions
    const slopes = gradient.gradient(gradient.bowl, .{ 2, 1 });
    try out.writeAll("\nat 2, 1, towards   it's this steep\n");
    for ([_]f64{ 0, 30, 50.2, 90, 140.2, 230.2 }) |degrees| {
        const steep = gradient.towards(slopes, degrees);
        try out.print("{d:>13} deg   {d:>8.2}\n", .{ degrees, if (@abs(steep) < 0.005) 0 else steep });
    }
    // #endregion directions

    // #region rates
    try out.writeAll("\nx^2/10 + y^2 from 5, 1    after 10 steps    after 50 steps\n");
    for ([_]f64{ 0.1, 0.5, 0.9, 1.05 }) |rate| {
        var p: Point = .{ 5, 1 };
        try out.print("rate {d:>4}          ", .{rate});
        for (1..51) |i| {
            p = gradient.step(gradient.valley, p, rate);
            if (i == 10 or i == 50) try out.print("  {d:>7.3} {d:>8.3}", .{ p[0], tidy(p[1]) });
        }
        try out.writeAll("\n");
    }
    // #endregion rates
}

/// Rounding leaves a tiny number where 0 belongs, and "-0.00" looks odd.
fn tidy(x: f64) f64 {
    return if (@abs(x) < 5e-4) 0 else x;
}

// #region map
/// The land from above. Each letter is a height, from a at the bottom, and between two letters there's a line of the map.
fn map(land: gradient.Land) Plot {
    var plot: Plot = .{ .window = window };
    for (0..17) |l| for (0..49) |c| {
        const x = -6 + @as(f64, @floatFromInt(c)) / 4;
        const y = 4 - @as(f64, @floatFromInt(l)) / 2;
        const level = @min(@sqrt(gradient.height(land, .{ x, y })) * 1.5, 25);
        // Every second level is left empty, so the rings show.
        const letter: u8 = @intFromFloat(level);
        plot.cells[l][c] = if (letter % 2 == 0) 'a' + letter / 2 else ' ';
    };
    return plot;
}
// #endregion map

// #region slices
/// First only x moves, and then only y. The other number holds still, and what's left is an ordinary graph.
fn slices(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..2) |axis| for (0..121) |i| {
        var p: Point = .{ 1, 0.5 };
        p[axis] = 1.5 * @sin(@as(f64, @floatFromInt(i)) * std.math.tau / 120);
        const slopes = gradient.gradient(gradient.bowl, p);
        var plot: Plot = .init(.{ .left = -3, .right = 3, .low = -1, .high = 7 });
        for (0..481) |j| {
            var q = p;
            q[axis] = -3 + @as(f64, @floatFromInt(j)) / 80;
            plot.dot(q[axis], gradient.height(gradient.bowl, q), '.');
        }
        const here = gradient.height(gradient.bowl, p);
        plot.straight(p[axis], here, slopes[axis], '*');
        plot.dot(p[axis], here, 'O');
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "only {s} moves: x {d:.2}, y {d:.2}, slope {d:.2}", .{
            if (axis == 0) "x" else "y", p[0], p[1], slopes[axis],
        }) catch unreachable);
        try pause(io, out, 40);
    };
}
// #endregion slices

// #region around
/// An arrow of length 2 goes round a place. How steep is it in that direction?
fn around(io: std.Io, out: *std.Io.Writer) !void {
    const p: Point = .{ 2, 1 };
    const slopes = gradient.gradient(gradient.bowl, p);
    const land = map(gradient.bowl);
    while (true) for (0..120) |i| {
        const degrees: f64 = @floatFromInt(3 * i);
        const angle = std.math.degreesToRadians(degrees);
        var plot = land;
        plot.between(p, .{ p[0] + 2 * @cos(angle), p[1] + 2 * @sin(angle) }, '*');
        plot.dot(p[0], p[1], 'O');
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "towards {d:>3} degrees: {d:>6.2}", .{
            degrees, gradient.towards(slopes, degrees),
        }) catch unreachable);
        try pause(io, out, 50);
    };
}
// #endregion around

// #region valley
/// Three walks downhill: slowly, fast from side to side, and to one of two hollows.
fn valley(io: std.Io, out: *std.Io.Writer) !void {
    const walks = [_]struct { gradient.Land, Point, f64 }{
        .{ gradient.valley, .{ 5, 2 }, 0.2 },
        .{ gradient.valley, .{ 5, 2 }, 0.95 },
        .{ gradient.hollows, .{ 0.2, 3 }, 0.1 },
        .{ gradient.hollows, .{ -0.2, 3 }, 0.1 },
    };
    while (true) for (walks) |walk| {
        const land, var p, const rate = walk;
        var plot = map(land);
        for (0..41) |i| {
            const next = gradient.step(land, p, rate);
            plot.dot(p[0], p[1], 'O');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "rate {d}, step {d}: height {d:.3}", .{ rate, i, gradient.height(land, p) }) catch unreachable);
            plot.between(p, next, '*');
            p = next;
            try pause(io, out, 150);
        }
        try pause(io, out, 1000);
    };
}
// #endregion valley

/// The plot over the last one: each line clears what's left of the old one.
fn show(out: *std.Io.Writer, plot: Plot, name: []const u8) !void {
    try out.print("\x1b[H{s}\x1b[K\n", .{name});
    for (plot.cells) |cells| try out.print("{s}\x1b[K\n", .{&cells});
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

test {
    _ = gradient;
    _ = @import("agama.zig");
    _ = @import("derivative.zig");
    _ = @import("functions.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
}
