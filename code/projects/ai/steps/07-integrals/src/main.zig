//! ai: artificial intelligence from the ground up. Step 7: areas from thin strips, and chance.
//! `zig build run` prints numbers. `zig build run -- strips`, `area` and `bell` move until you press Ctrl+C.

const std = @import("std");
const integral = @import("integral.zig");
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, strips, area, bell };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("strips, area or bell\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    switch (mode) {
        .all => try all(out),
        .strips => try strips(init.io, out),
        .area => try area(init.io, out),
        .bell => try bell(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region strips
    try out.writeAll("x^2 from 0 to 3   left edge     middle\n");
    for ([_]usize{ 3, 6, 12, 24, 1000 }) |count| {
        try out.print("{d:>4} strips      {d:>9.5}  {d:>9.5}\n", .{
            count, integral.byLeftEdge(integral.square, 0, 3, count), integral.area(integral.square, 0, 3, count),
        });
    }
    // #endregion strips

    // #region undo
    try out.writeAll("\n   x   area under cos so far     sin x\n");
    for ([_]f64{ 0.5, 1, std.math.pi / 2.0, 2, 3 }) |x| {
        const sum = integral.area(integral.cosine, 0, x, 1000);
        try out.print("{d:>4.2}   {d:>22.5}   {d:>7.5}\n", .{ x, sum, @sin(x) });
    }
    // #endregion undo

    // #region chance
    // The same numbers from chance itself: how many of a million fall in there?
    var prng: std.Random.DefaultPrng = .init(7);
    const random = prng.random();
    var inside: [3]u32 = @splat(0);
    for (0..1_000_000) |_| {
        const x = @abs(random.floatNorm(f64));
        for (&inside, 1..) |*count, width| {
            if (x < @as(f64, @floatFromInt(width))) count.* += 1;
        }
    }
    try out.writeAll("\nbetween         area    of a million\n");
    for (inside, 1..) |count, width| {
        const w: f64 = @floatFromInt(width);
        try out.print("-{d} and {d}   {d:>7.3}%   {d:>13}\n", .{ width, width, 100 * integral.chance(-w, w), count });
    }
    // #endregion chance
}

// #region strips-mode
/// The same area from 1, 2, 4, 8 and 16 strips, and then 48.
fn strips(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]usize{ 1, 2, 4, 8, 16, 48 }) |count| {
        var plot: Plot = .init(.{ .left = 0, .right = 3, .low = 0, .high = 9.6 });
        const wide = 3 / @as(f64, @floatFromInt(count));
        for (0..count) |i| {
            const left = @as(f64, @floatFromInt(i)) * wide;
            const height = integral.square(left + wide / 2);
            for (0..49) |column| {
                const x = @as(f64, @floatFromInt(column)) / 16;
                if (x >= left and x < left + wide) fill(&plot, x, height, if (i % 2 == 0) '#' else '=');
            }
        }
        for (0..385) |i| {
            const x = @as(f64, @floatFromInt(i)) / 128;
            plot.dot(x, integral.square(x), '*');
        }
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "{d} strips: {d:.4} (it's 9)", .{ count, integral.area(integral.square, 0, 3, count) }) catch unreachable);
        try pause(io, out, 1200);
    };
}
// #endregion strips-mode

// #region area-mode
/// The area under the cosine grows as you go to the right, and draws a sine.
fn area(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..97) |now| {
        var plot: Plot = .init(.{ .left = 0, .right = 6.4, .low = -1.2, .high = 1.2 });
        const end = @as(f64, @floatFromInt(now)) / 15;
        for (0..385) |i| {
            const x = @as(f64, @floatFromInt(i)) / 60;
            plot.dot(x, @cos(x), '.');
            if (x > end) continue;
            fill(&plot, x, @cos(x), '#');
        }
        for (0..now + 1) |i| {
            const x = @as(f64, @floatFromInt(i)) / 15;
            plot.dot(x, integral.area(integral.cosine, 0, x, 200), 'o');
        }
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "to {d:.2}: height {d:>5.2}, area so far {d:>5.2}", .{
            end, @cos(end), integral.area(integral.cosine, 0, end, 200),
        }) catch unreachable);
        try pause(io, out, if (now == 96) 1500 else 60);
    };
}
// #endregion area-mode

// #region bell-mode
/// From the middle outwards: how much of all chance is in there?
fn bell(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..73) |now| {
        const end = @as(f64, @floatFromInt(now)) / 20;
        var plot: Plot = .init(.{ .left = -4, .right = 4, .low = 0, .high = 0.42 });
        for (0..513) |i| {
            const x = -4 + @as(f64, @floatFromInt(i)) / 64;
            if (@abs(x) <= end) fill(&plot, x, integral.bell(x), '#');
            plot.dot(x, integral.bell(x), '*');
        }
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "between -{d:.2} and {d:.2}: {d:.2}%", .{ end, end, 100 * integral.chance(-end, end) }) catch unreachable);
        try pause(io, out, if (now % 20 == 0 and now > 0) 1200 else 70);
    };
}
// #endregion bell-mode

/// A column from 0 up, or down, to a height.
fn fill(plot: *Plot, x: f64, height: f64, mark: u8) void {
    for (0..41) |i| plot.dot(x, height * @as(f64, @floatFromInt(i)) / 40, mark);
}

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
    _ = integral;
    _ = @import("agama.zig");
    _ = @import("derivative.zig");
    _ = @import("eigen.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("taylor.zig");
}
