//! ai: artificial intelligence from the ground up. Step 3: matrices move whole spaces.
//! `zig build run` prints numbers and pictures. `zig build run -- space`, `again`, `flatten` and `cube` move until you press
//! Ctrl+C.

const std = @import("std");
const agama = @import("agama.zig");
const matrix = @import("matrix.zig");
const Matrix = matrix.Matrix;
const Square = matrix.Square;
const Plot = @import("plot.zig").Plot;

/// A character is twice as high as it's wide, so this window doesn't squeeze what's in it.
const window: @import("plot.zig").Window = .{ .left = -6, .right = 6 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, space, again, flatten, cube };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("space, again, flatten or cube\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    switch (mode) {
        .all => try all(out),
        .space => try space(init.io, out),
        .again => try again(init.io, out),
        .flatten => try flatten(init.io, out),
        .cube => try cube(init.io, out),
    }
}

const flat: Square = .{ .numbers = .{ .{ 1, 2 }, .{ 0.5, 1 } } };

fn all(out: *std.Io.Writer) !void {
    var plot: Plot = .init(window);
    agama.draw(&plot, matrix.same, '.');
    agama.draw(&plot, matrix.turn(90), '#');
    try out.writeAll("Agama, and turned by 90 degrees\n");
    try plot.write(out);

    // #region turns
    const third = matrix.turn(30);
    try out.writeAll("\nturned by 30 three times     turned by 90\n");
    for (third.times(2, third).times(2, third).numbers, matrix.turn(90).numbers) |a, b| {
        try out.print("{d:>8.3} {d:>8.3}          {d:>8.3} {d:>8.3}\n", .{ tidy(a[0]), tidy(a[1]), tidy(b[0]), tidy(b[1]) });
    }
    // #endregion turns

    // #region often
    try out.writeAll("\nlonger by   10 times   50 times    100 times\n");
    for ([_]f64{ 0.9, 1, 1.1 }) |longer| {
        try out.print("{d:>9}", .{longer});
        const once: Square = .{ .numbers = .{ .{ longer, 0 }, .{ 0, longer } } };
        var m = matrix.same;
        for (1..101) |i| {
            m = once.times(2, m);
            if (i == 10 or i == 50 or i == 100) try out.print(" {d:>10.5}", .{m.move(.{ 1, 0 })[0]});
        }
        try out.writeAll("\n");
    }
    // #endregion often

    // #region flat
    try out.writeAll("\na flat matrix: every area gets ");
    try out.print("{d} times as large\n", .{matrix.larger(flat)});
    for ([_][2]f64{ .{ 2, 0 }, .{ 0, 1 }, .{ 4, -1 } }) |point| {
        try out.print("{d:>3}, {d:>2} goes to {d}, {d}\n", .{ point[0], point[1], flat.move(point)[0], flat.move(point)[1] });
    }
    try out.print("a way back? {s}\n", .{if (matrix.back(flat) == null) "no" else "yes"});
    // #endregion flat

    // #region shapes
    const first: Matrix(3, 2) = .{ .numbers = .{ .{ 1, 1 }, .{ 1, -1 }, .{ 0, 2 } } }; // 2 numbers in, 3 out
    const second: Matrix(1, 3) = .{ .numbers = .{.{ 1, 2, -1 }} }; // 3 in, 1 out: a neuron without its bias
    const both = second.times(2, first); // so 2 in, 1 out
    try out.print("\ntwo layers: {any}, then {any}\n", .{ first.move(.{ 3, 2 }), second.move(first.move(.{ 3, 2 })) });
    try out.print("in one:     {any}, with the weights {any}\n", .{ both.move(.{ 3, 2 }), both.numbers[0] });
    // #endregion shapes
}

/// Rounding leaves a tiny number where 0 belongs, and "-0.000" looks odd.
fn tidy(x: f64) f64 {
    return if (@abs(x) < 1e-9) 0 else x;
}

// #region space
/// The squares of the paper, and Agama on it, go where a few matrices take them.
fn space(io: std.Io, out: *std.Io.Writer) !void {
    const kinds = [_]struct { []const u8, Square }{
        .{ "a turn by 45 degrees", matrix.turn(45) },
        .{ "wider and lower", .{ .numbers = .{ .{ 1.5, 0 }, .{ 0, 0.5 } } } },
        .{ "a slant", .{ .numbers = .{ .{ 1, 1 }, .{ 0, 1 } } } },
        .{ "a mirror", .{ .numbers = .{ .{ -1, 0 }, .{ 0, 1 } } } },
        .{ "flat", flat },
    };
    while (true) for (kinds) |kind| {
        const name, const goal = kind;
        for (0..101) |i| {
            // There, a moment's rest, and back.
            const time = @as(f64, @floatFromInt(i)) / 100;
            const m = matrix.part(goal, @min(1, 3 * @min(time, 1 - time)));
            var plot: Plot = .init(window);
            paper(&plot, m);
            agama.draw(&plot, m, '#');
            try show(out, plot, name);
            try pause(io, out, 40);
        }
    };
}

/// Every second line of the squared paper.
fn paper(plot: *Plot, m: Square) void {
    var at: f64 = -8;
    while (at <= 8) : (at += 2) {
        plot.between(m.move(.{ at, -8 }), m.move(.{ at, 8 }), '.');
        plot.between(m.move(.{ -8, at }), m.move(.{ 8, at }), '.');
    }
}
// #endregion space

// #region again
/// The same matrix again and again: a turn, and a little shorter, equally long or longer.
fn again(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 0.95, 1, 1.05 }) |longer| {
        const once = matrix.turn(15).times(2, .{ .numbers = .{ .{ longer, 0 }, .{ 0, longer } } });
        var plot: Plot = .init(window);
        var point: [2]f64 = if (longer > 1) .{ 0.5, 0 } else .{ 3.5, 0 };
        for (0..61) |i| {
            plot.dot(point[0], point[1], 'o');
            var name: [64]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} times as long, {d} times over", .{ longer, i }) catch unreachable);
            point = once.move(point);
            try pause(io, out, 80);
        }
        try pause(io, out, 1000);
    };
}
// #endregion again

// #region flatten
/// The space gets flat. A and B are two points, until they aren't.
fn flatten(io: std.Io, out: *std.Io.Writer) !void {
    var time: f64 = 0;
    while (true) : (time += 0.03) {
        const m = matrix.part(flat, (1 - @cos(time)) / 2);
        var plot: Plot = .init(window);
        paper(&plot, m);
        const a = m.move(.{ 2, 0 });
        const b = m.move(.{ 0, 1 });
        plot.dot(a[0], a[1], 'A');
        plot.dot(b[0], b[1], 'B');
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "areas get {d:.2} times as large", .{matrix.larger(m)}) catch unreachable);
        try pause(io, out, 40);
    }
}
// #endregion flatten

// #region cube
/// A cube has corners of 3 numbers, and a picture has points of 2. A 2 x 3 matrix goes from one to the other.
fn cube(io: std.Io, out: *std.Io.Writer) !void {
    var degrees: f64 = 0;
    while (true) : (degrees += 2) {
        const camera = matrix.camera(degrees);
        var plot: Plot = .init(window);
        for (0..8) |i| for (0..3) |axis| {
            // Each corner is three yes or no: right, up, near. An edge changes one of them.
            const other = i ^ (@as(usize, 1) << @intCast(axis));
            if (other > i) plot.between(camera.move(corner(i)), camera.move(corner(other)), '#');
        };
        try show(out, plot, "a cube in space, on flat paper");
        try pause(io, out, 40);
    }
}

fn corner(number: usize) [3]f64 {
    var out: [3]f64 = undefined;
    for (&out, 0..) |*side, axis| side.* = if (number >> @intCast(axis) & 1 == 1) 2 else -2;
    return out;
}
// #endregion cube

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
    _ = agama;
    _ = matrix;
    _ = @import("derivative.zig");
    _ = @import("functions.zig");
    _ = @import("plot.zig");
}
