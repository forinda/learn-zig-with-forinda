//! ai: artificial intelligence from the ground up. Step 5: how a curve bends, and how large a step may be.
//! `zig build run` prints numbers. `zig build run -- touch`, `series` and `rate` move until you press Ctrl+C.

const std = @import("std");
const taylor = @import("taylor.zig");
const Value = taylor.Value;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, touch, series, rate };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("touch, series or rate\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    switch (mode) {
        .all => try all(out),
        .touch => try touch(init.io, out),
        .series => try series(init.io, out),
        .rate => try rates(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region near
    const here = Value.exp(.variable(0));
    try out.writeAll("e^x near 0      real       line   parabola\n");
    for ([_]f64{ 1, 0.5, 0.1, 0.01 }) |h| {
        try out.print("{d:>10} {d:>9.6}  {d:>9.6}  {d:>9.6}\n", .{ h, @exp(h), taylor.line(here, h), taylor.parabola(here, h) });
    }
    // #endregion near

    // #region series
    try out.writeAll("\nparts   e^1 from its series\n");
    for ([_]usize{ 1, 2, 3, 4, 5, 8, 12, 18 }) |parts| try out.print("{d:>5}   {d:.12}\n", .{ parts, taylor.exp(1, parts) });
    // #endregion series

    // #region rates
    try out.writeAll("\nx after 10 steps from 1    bend 1        bend 4\n");
    for ([_]f64{ 0.1, 0.25, 0.45, 0.55, 1, 2.1 }) |rate| {
        try out.print("rate {d:>4}          ", .{rate});
        for ([_]f64{ 1, 4 }) |bend| {
            var x: f64 = 1;
            for (0..10) |_| x -= rate * bend * x;
            try out.print(" {d:>13.5}", .{x});
        }
        try out.writeAll("\n");
    }
    // #endregion rates

    // #region newton
    try out.writeAll("\ndownhill on e^x - 2x from 2     rate 0.1        Newton\n");
    var slow: f64 = 2;
    var fast: f64 = 2;
    for (1..7) |i| {
        slow -= 0.1 * taylor.dip(.variable(slow)).slope;
        fast = taylor.newton(taylor.dip, fast);
        try out.print("step {d}                  {d:>14.10} {d:>14.10}\n", .{ i, slow, fast });
    }
    try out.print("ln 2                    {d:>14.10}\n", .{@log(@as(f64, 2))});
    // #endregion newton
}

// #region touch
/// A point goes along e^x - 2x, with the line and the parabola that fit there.
fn touch(io: std.Io, out: *std.Io.Writer) !void {
    var time: f64 = 0;
    while (true) : (time += 0.04) {
        const x = 0.4 + 1.6 * @sin(time);
        const here = taylor.dip(.variable(x));
        var plot: Plot = .init(.{ .left = -3, .right = 3, .low = -1, .high = 7 });
        for (0..481) |i| {
            const h = -3 + @as(f64, @floatFromInt(i)) / 80 - x;
            plot.dot(x + h, taylor.line(here, h), '.');
            plot.dot(x + h, taylor.parabola(here, h), 'p');
        }
        for (0..481) |i| {
            const other = -3 + @as(f64, @floatFromInt(i)) / 80;
            plot.dot(other, taylor.at(taylor.dip, other), '*');
        }
        plot.dot(x, here.y, 'O');
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "x {d:>5.2}   slope {d:>5.2}   bend {d:>5.2}", .{ x, here.slope, here.bend }) catch unreachable);
        try pause(io, out, 50);
    }
}
// #endregion touch

// #region series
/// e^x, and its series with one more part each time.
fn series(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (1..13) |parts| {
        var plot: Plot = .init(.{ .left = -5, .right = 3, .low = -3, .high = 9 });
        for (0..513) |i| {
            const x = -5 + @as(f64, @floatFromInt(i)) / 64;
            plot.dot(x, @exp(x), '.');
            plot.dot(x, taylor.exp(x, parts), '*');
        }
        var name: [32]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "{d} parts", .{parts}) catch unreachable);
        try pause(io, out, 900);
    };
}
// #endregion series

// #region rate
/// Downhill in the bowl x²/2, whose bend is 1, with four rates.
fn rates(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 0.3, 1, 1.8, 2.05 }) |rate| {
        var plot: Plot = .init(.{ .left = -6, .right = 6, .low = -1, .high = 15 });
        for (0..769) |i| {
            const x = -6 + @as(f64, @floatFromInt(i)) / 64;
            plot.dot(x, x * x / 2, '.');
        }
        var x: f64 = 4;
        for (0..16) |i| {
            plot.dot(x, x * x / 2, 'O');
            var name: [64]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "rate {d}, step {d}: x {d:.3}", .{ rate, i, x }) catch unreachable);
            const next = x - rate * x;
            plot.between(.{ x, x * x / 2 }, .{ next, next * next / 2 }, '*');
            x = next;
            try pause(io, out, 300);
        }
        try pause(io, out, 1000);
    };
}
// #endregion rate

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
    _ = taylor;
    _ = @import("agama.zig");
    _ = @import("derivative.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
}
