//! ai: artificial intelligence from the ground up. Step 15: learning the noise, and how to prevent it.
//! `zig build run` prints numbers. `zig build run -- bends`, `again`, `hold` and `more` move until you press Ctrl+C.

const std = @import("std");
const curve = @import("curve.zig");
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, bends, again, hold, more };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("bends, again, hold or more\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .bends => try bends(init.io, random, out),
        .again => try again(init.io, random, out),
        .hold => try hold(init.io, random, out),
        .more => try more(init.io, random, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region bends
    var prng: std.Random.DefaultPrng = .init(15);
    const random = prng.random();
    var xs: [20]f64 = undefined;
    var ys: [20]f64 = undefined;
    var other_xs: [500]f64 = undefined;
    var other_ys: [500]f64 = undefined;
    curve.points(random, &xs, &ys);
    curve.points(random, &other_xs, &other_ys);
    try out.writeAll("power   loss on 20 it learned   loss on 500 others   weights squared\n");
    for ([_]usize{ 1, 2, 3, 4, 5, 6, 8, 10, 12, 15 }) |power| {
        const one = curve.fit(&xs, &ys, power, 0);
        try out.print("{d:>5} {d:>23.3} {d:>20.3} {d:>17.0}\n", .{ power, one.loss(&xs, &ys), one.loss(&other_xs, &other_ys), one.size() });
    }
    // #endregion bends

    // #region parts
    try out.writeAll("\npower   bias²   variance   together\n");
    for ([_]usize{ 1, 3, 5, 7, 9 }) |power| {
        const one = curve.parts(random, power, 0);
        try out.print("{d:>5} {d:>7.3} {d:>10.3} {d:>10.3}\n", .{ power, one.bias, one.variance, one.both });
    }
    // #endregion parts

    // #region hold
    try out.writeAll("\n  hold   loss on 20 it learned   loss on 500 others   weights squared\n");
    for ([_]f64{ 0, 1e-6, 1e-4, 1e-3, 1e-2, 1e-1, 1 }) |strength| {
        const one = curve.fit(&xs, &ys, 15, strength);
        try out.print("{d:>6} {d:>23.3} {d:>20.3} {d:>17.1}\n", .{ strength, one.loss(&xs, &ys), one.loss(&other_xs, &other_ys), one.size() });
    }
    // #endregion hold

    // #region more
    try out.writeAll("\npoints   power 1   power 15   (loss on the 500 others)\n");
    for ([_]usize{ 20, 50, 200, 1000, 10_000 }) |count| {
        var many_xs: [10_000]f64 = undefined;
        var many_ys: [10_000]f64 = undefined;
        curve.points(random, many_xs[0..count], many_ys[0..count]);
        try out.print("{d:>6}", .{count});
        for ([_]usize{ 1, 15 }) |power| {
            try out.print("{d:>10.3}", .{curve.fit(many_xs[0..count], many_ys[0..count], power, 0).loss(&other_xs, &other_ys)});
        }
        try out.writeAll("\n");
    }
    // #endregion more
}

fn draw(plot: *Plot, one: curve.Curve, letter: u8) void {
    for (0..401) |i| {
        const x = -1 + @as(f64, @floatFromInt(i)) / 200;
        plot.dot(x, one.at(x), letter);
    }
}

const window: Plot = .init(.{ .left = -1, .right = 1, .low = -2, .high = 2 });

// #region bends-mode
/// The same 20 points, and a curve with more and more bends. '.' is what's really behind the points.
fn bends(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var xs: [20]f64 = undefined;
        var ys: [20]f64 = undefined;
        var other_xs: [500]f64 = undefined;
        var other_ys: [500]f64 = undefined;
        curve.points(random, &xs, &ys);
        curve.points(random, &other_xs, &other_ys);
        for (1..curve.most + 1) |power| {
            const one = curve.fit(&xs, &ys, power, 0);
            var plot = window;
            for (0..401) |i| {
                const x = -1 + @as(f64, @floatFromInt(i)) / 200;
                plot.dot(x, curve.truth(x), '.');
            }
            draw(&plot, one, '*');
            for (xs, ys) |x, y| plot.dot(x, y, 'o');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "power {d}: loss {d:.3} here, {d:.3} on others", .{ power, one.loss(&xs, &ys), one.loss(&other_xs, &other_ys) }) catch unreachable);
            try pause(io, out, 700);
        }
        try pause(io, out, 1200);
    }
}
// #endregion bends-mode

// #region again
/// New points each time: a line hardly moves, but it's always wrong. A curve with many bends goes somewhere else each time.
fn again(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]usize{ 1, 5, 12 }) |power| {
        var trail = window;
        for (0..16) |turn| {
            var xs: [20]f64 = undefined;
            var ys: [20]f64 = undefined;
            curve.points(random, &xs, &ys);
            const one = curve.fit(&xs, &ys, power, 0);
            var plot = trail;
            draw(&plot, one, '*');
            draw(&trail, one, '.');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "power {d}: 20 new points, for the {d}. time", .{ power, turn + 1 }) catch unreachable);
            try pause(io, out, 300);
        }
        try pause(io, out, 1200);
    };
}
// #endregion again

// #region hold-mode
/// Power 15, and its weights are held down more and more. Then they're let go again.
fn hold(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var xs: [20]f64 = undefined;
        var ys: [20]f64 = undefined;
        curve.points(random, &xs, &ys);
        for (0..121) |i| {
            const down = 60 - @abs(@as(f64, @floatFromInt(i)) - 60); // up to 60 and back
            const strength = std.math.pow(f64, 10, -9 + down / 6);
            const one = curve.fit(&xs, &ys, 15, strength);
            var plot = window;
            draw(&plot, one, '*');
            for (xs, ys) |x, y| plot.dot(x, y, 'o');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "hold {e:.1}: weights squared {d:.1}, loss {d:.3}", .{ strength, one.size(), one.loss(&xs, &ys) }) catch unreachable);
            try pause(io, out, 90);
        }
    }
}
// #endregion hold-mode

// #region more-mode
/// Power 15 again, but with more and more points. It settles down all by itself.
fn more(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]usize{ 16, 20, 25, 32, 40, 50, 64, 80, 100, 130, 160, 200 }) |count| {
        var xs: [200]f64 = undefined;
        var ys: [200]f64 = undefined;
        curve.points(random, xs[0..count], ys[0..count]);
        const one = curve.fit(xs[0..count], ys[0..count], 15, 0);
        var plot = window;
        for (xs[0..count], ys[0..count]) |x, y| plot.dot(x, y, 'o');
        draw(&plot, one, '*');
        var name: [80]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "power 15, {d} points: loss {d:.3}", .{ count, one.loss(xs[0..count], ys[0..count]) }) catch unreachable);
        try pause(io, out, 900);
    };
}
// #endregion more-mode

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
    _ = @import("agama.zig");
    _ = @import("bayes.zig");
    _ = @import("confidence.zig");
    _ = @import("curve.zig");
    _ = @import("derivative.zig");
    _ = @import("eigen.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("integral.zig");
    _ = @import("likelihood.zig");
    _ = @import("logistic.zig");
    _ = @import("mail.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("split.zig");
    _ = @import("taylor.zig");
    _ = @import("words.zig");
}
