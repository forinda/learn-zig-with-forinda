//! ai: artificial intelligence from the ground up. Step 2: derivatives, the slope of a curve at a single place.
//! `zig build run` prints measured slopes, and the same ones by the rules. `zig build run -- closer`, `tangent`, `area` and
//! `chain` move until you press Ctrl+C.

const std = @import("std");
const derivative = @import("derivative.zig");
const Value = derivative.Value;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, closer, tangent, area, chain };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("closer, tangent, area or chain\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    switch (mode) {
        .all => try all(out),
        .closer => try closer(init.io, out),
        .tangent => try tangent(init.io, out),
        .area => try area(init.io, out),
        .chain => try chain(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region limit
    try out.writeAll("x^2 at 1:      h   slope\n");
    for ([_]f64{ 2, 1, 0.5, 0.1, 0.01, 0.001 }) |h| {
        try out.print("{d:>16} {d:>7.3}\n", .{ h, derivative.between(derivative.square, 1, h) });
    }
    // #endregion limit

    // #region rules
    try out.writeAll("\nat x = 2        paper   by rules   measured\n");
    for (derivative.examples) |example| {
        try out.print("{s:<12} {d:>8.4} {d:>10.4} {d:>10.4}\n", .{
            example.name, example.paper(2), example.function(.variable(2)).slope, derivative.measured(example.function, 2, 1e-5),
        });
    }
    // #endregion rules

    // #region small
    try out.writeAll("\ne^x at 1:  h   off, one side   off, both sides\n");
    var h: f64 = 0.1;
    for (1..16) |digits| {
        try out.print("       1e-{d:<2} {e:>15.0} {e:>17.0}\n", .{
            digits, @abs(derivative.between(Value.exp, 1, h) - std.math.e), @abs(derivative.measured(Value.exp, 1, h) - std.math.e),
        });
        h /= 10;
    }
    // #endregion small
}

// #region closer
/// Two points on the graph of x², and the line through them. The second one comes closer and closer.
fn closer(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..90) |i| {
        const h = 1.5 * std.math.pow(f64, 0.94, @floatFromInt(i));
        const slope = derivative.between(derivative.square, 1, h);
        var plot: Plot = .init(.{ .left = -2, .right = 4, .low = -1, .high = 7 });
        plot.graph(plain(derivative.square), '.');
        plot.straight(1, 1, slope, '*');
        plot.dot(1, 1, 'O');
        plot.dot(1 + h, (1 + h) * (1 + h), 'O');
        try show(out, plot);
        try out.print("h {d:.4}   slope {d:.4}\x1b[K\n", .{ h, slope });
        try pause(io, out, if (i == 89) 1500 else 60);
    };
}
// #endregion closer

// #region tangent
/// A point goes along three graphs with the line that has its slope. The s are the slopes it has had so far: a graph too.
fn tangent(io: std.Io, out: *std.Io.Writer) !void {
    const functions = [_]*const fn (Value) Value{ derivative.square, derivative.hills, Value.exp };
    while (true) inline for (functions) |function| {
        for (0..121) |i| {
            const x = -3 + @as(f64, @floatFromInt(i)) / 20;
            const here = function(.variable(x));
            var plot: Plot = .init(.{});
            plot.graph(plain(function), '.');
            plot.straight(x, here.y, here.slope, '*');
            for (0..i + 1) |j| {
                const before = -3 + @as(f64, @floatFromInt(j)) / 20;
                plot.dot(before, function(.variable(before)).slope, 's');
            }
            plot.dot(x, here.y, 'O');
            try show(out, plot);
            try out.print("x {d:>5.2}   y {d:>5.2}   slope {d:>5.2}\x1b[K\n", .{ x, here.y, here.slope });
            try pause(io, out, 50);
        }
    };
}
// #endregion tangent

/// A function for the plotter: only the number, without its slope.
fn plain(comptime function: *const fn (Value) Value) *const fn (f64) f64 {
    return struct {
        fn f(x: f64) f64 {
            return derivative.at(function, x);
        }
    }.f;
}

// #region area
/// A rectangle, 3 by 2, whose sides both grow by h. The new area is two strips and a corner.
fn area(io: std.Io, out: *std.Io.Writer) !void {
    var time: f64 = 0;
    while (true) : (time += 0.04) {
        const h = 0.75 * (1 + @cos(time)); // from 1.5 down to 0, and back
        const a = 8 * 3; // 8 characters or 4 lines are 1 long
        const b = 4 * 2;
        const wide: usize = @intFromFloat(@round(8 * h));
        const high: usize = @intFromFloat(@round(4 * h));
        try out.writeAll("\x1b[H");
        for (0..14) |l| {
            for (0..a + 12) |c| try out.writeByte(if (l < b and c < a) '#' //
                else if (l < b and c < a + wide) '1' //
                else if (l < b + high and c < a) '2' //
                else if (l < b + high and c < a + wide) '+' //
                else ' ');
            try out.writeAll("\x1b[K\n");
        }
        try out.print("h {d:.3}   strips {d:.3} + {d:.3}   corner {d:.3}\x1b[K\n", .{ h, 2 * h, 3 * h, h * h });
        try out.writeAll("for each h: 2 + 3, and the corner still ");
        try out.print("{d:.3}\x1b[K\n", .{h});
        try pause(io, out, 60);
    }
}
// #endregion area

// #region chain
/// x moves to and fro. u moves twice as far, and y three times as far as u.
fn chain(io: std.Io, out: *std.Io.Writer) !void {
    var time: f64 = 0;
    while (true) : (time += 0.06) {
        const x = @sin(time);
        try out.writeAll("\x1b[H");
        for ([_]struct { u8, f64 }{ .{ 'x', x }, .{ 'u', 2 * x }, .{ 'y', 3 * (2 * x) } }) |row| {
            const name, const number = row;
            var track: [61]u8 = @splat('-');
            track[30] = '+';
            track[@intFromFloat(@round(30 + 5 * number))] = 'O';
            try out.print("{c} {s} {d:>5.2}\x1b[K\n\x1b[K\n", .{ name, track, number });
        }
        try pause(io, out, 50);
    }
}
// #endregion chain

/// The plot over the last one: each line clears what's left of the old one.
fn show(out: *std.Io.Writer, plot: Plot) !void {
    try out.writeAll("\x1b[H");
    for (plot.cells) |cells| try out.print("{s}\x1b[K\n", .{&cells});
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

test {
    _ = derivative;
    _ = @import("functions.zig");
    _ = @import("plot.zig");
}
