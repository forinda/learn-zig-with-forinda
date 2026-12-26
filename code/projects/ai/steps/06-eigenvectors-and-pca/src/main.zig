//! ai: artificial intelligence from the ground up. Step 6: directions that only stretch, and a picture of words.
//! `zig build run` prints numbers and the words. `zig build run -- around`, `power`, `cloud` and `words` move until you press
//! Ctrl+C.

const std = @import("std");
const eigen = @import("eigen.zig");
const Matrix = @import("matrix.zig").Matrix;
const Plot = @import("plot.zig").Plot;
const words = @import("words.zig").words;

/// A character is twice as high as it's wide, so this window doesn't squeeze what's in it.
const window: @import("plot.zig").Window = .{ .left = -6, .right = 6 };
const example: Matrix(2, 2) = .{ .numbers = .{ .{ 2, 1 }, .{ 1, 2 } } };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, around, power, cloud, words };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("around, power, cloud or words\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    switch (mode) {
        .all => try all(out),
        .around => try around(init.io, out),
        .power => try power(init.io, out),
        .cloud => try cloud(init.io, out),
        .words => try morph(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region power
    try out.writeAll("again and again, from 1, 0\n");
    var v = [_]f64{ 1, 0 };
    for (0..7) |i| {
        const angle = std.math.radiansToDegrees(std.math.atan2(v[1], v[0]));
        try out.print("{d}   {d:>5}, {d:>4}   {d:>6.2} degrees\n", .{ i, v[0], v[1], angle });
        v = example.move(v);
    }
    // #endregion power

    // #region words
    const picture: Picture = .init();
    try out.writeAll("\nthe 8 directions of the words, and how much of the spread each one has\n");
    var rest = picture.spread;
    var total: f64 = 0;
    for (0..8) |i| total += picture.spread.numbers[i][i];
    for (0..8) |i| {
        const pair = eigen.strongest(8, rest);
        rest = eigen.without(8, rest, pair);
        try out.print("{d}  {d:>6.3}  {d:>5.1}%  after {d} rounds\n", .{ i + 1, pair.stretch, 100 * pair.stretch / total, pair.rounds });
    }
    try out.writeAll("\n");
    try picture.plot(1).write(out);
    // #endregion words
}

// #region picture
/// The words' 8 numbers, looked at from the side where they differ most.
const Picture = struct {
    centre: [8]f64,
    spread: Matrix(8, 8),
    first: [8]f64,
    second: [8]f64,

    fn init() Picture {
        var rows: [words.len][8]f64 = undefined;
        for (&rows, words) |*row, word| row.* = word[1];
        const spread = eigen.covariance(8, &rows);
        const first = eigen.strongest(8, spread);
        const second = eigen.strongest(8, eigen.without(8, spread, first));
        return .{ .centre = eigen.middle(8, &rows), .spread = spread, .first = first.direction, .second = second.direction };
    }

    /// 0: simply the first two of the 8 numbers. 1: the two strongest directions. And everything between.
    fn plot(picture: Picture, part: f64) Plot {
        var out: Plot = .init(.{ .left = -1.6, .right = 1.6, .low = -1.2, .high = 1.2 });
        for (words) |word| {
            var away = word[1];
            for (&away, picture.centre) |*number, middle| number.* -= middle;
            const x = eigen.dot(away, picture.first);
            const y = eigen.dot(away, picture.second);
            out.text(away[0] + (x - away[0]) * part, away[1] + (y - away[1]) * part, word[0]);
        }
        return out;
    }
};
// #endregion picture

// #region around
/// An arrow goes round, v, and the matrix moves it to M. Where do both point the same way?
fn around(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..180) |i| {
        const angle = std.math.degreesToRadians(@as(f64, @floatFromInt(2 * i)));
        const v = [_]f64{ @cos(angle), @sin(angle) };
        const moved = example.move(v);
        var plot: Plot = .init(window);
        plot.between(.{ 0, 0 }, moved, '.');
        plot.between(.{ 0, 0 }, v, '*');
        plot.dot(moved[0], moved[1], 'M');
        plot.dot(v[0], v[1], 'v');
        const turned = std.math.radiansToDegrees(std.math.atan2(v[0] * moved[1] - v[1] * moved[0], eigen.dot(v, moved)));
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "at {d:>3} degrees, turned by {d:>5.1}{s}", .{
            2 * i, turned, if (@abs(turned) < 1.5) "   only stretched!" else "",
        }) catch unreachable);
        try pause(io, out, if (@abs(turned) < 0.7) 700 else 50);
    };
}
// #endregion around

// #region power
/// Whatever arrow you begin with, after a few times it lies along the strongest direction.
fn power(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 0, 100, 134, 200, 300 }) |degrees| {
        const angle = std.math.degreesToRadians(degrees);
        var v = [_]f64{ 3.5 * @cos(angle), 3.5 * @sin(angle) };
        for (0..9) |i| {
            var plot: Plot = .init(window);
            plot.straight(0, 0, 1, '.');
            plot.between(.{ 0, 0 }, v, '*');
            plot.dot(v[0], v[1], 'v');
            var name: [64]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "from {d} degrees, {d} times over", .{ degrees, i }) catch unreachable);
            // The same length again each time, or it would soon be out of the picture.
            const moved = example.move(v);
            const length = @sqrt(eigen.dot(moved, moved));
            v = .{ 3.5 * moved[0] / length, 3.5 * moved[1] / length };
            try pause(io, out, 500);
        }
    };
}
// #endregion power

// #region cloud
/// A line turns in a cloud of points. How far apart are their shadows on it?
fn cloud(io: std.Io, out: *std.Io.Writer) !void {
    var prng: std.Random.DefaultPrng = .init(6);
    const random = prng.random();
    var points: [60][2]f64 = undefined;
    for (&points) |*point| {
        const along = 2 * random.floatNorm(f64);
        const across = 0.6 * random.floatNorm(f64);
        point.* = .{ 0.87 * along - 0.5 * across, 0.5 * along + 0.87 * across };
    }
    const spread = eigen.covariance(2, &points);
    const best = eigen.strongest(2, spread);
    while (true) for (0..90) |i| {
        const angle = std.math.degreesToRadians(@as(f64, @floatFromInt(2 * i)));
        const v = [_]f64{ @cos(angle), @sin(angle) };
        var plot: Plot = .init(window);
        for (points) |point| plot.dot(point[0], point[1], '.');
        for (points) |point| {
            const shadow = eigen.dot(point, v);
            plot.dot(shadow * v[0], shadow * v[1], '#');
        }
        var name: [64]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "at {d:>3} degrees the spread is {d:.2}, at most {d:.2}", .{
            2 * i, eigen.dot(v, spread.move(v)), best.stretch,
        }) catch unreachable);
        try pause(io, out, 60);
    };
}
// #endregion cloud

// #region morph
/// From two of the eight numbers to the two strongest directions, and back.
fn morph(io: std.Io, out: *std.Io.Writer) !void {
    const picture: Picture = .init();
    var time: f64 = 0;
    while (true) : (time += 0.03) {
        // A moment's rest at both ends.
        const part = std.math.clamp(0.5 - 0.8 * @cos(time), 0, 1);
        try show(out, picture.plot(part), if (part == 0) "the first two numbers" else if (part == 1) "the two strongest directions" else "");
        try pause(io, out, 50);
    }
}
// #endregion morph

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
    _ = eigen;
    _ = @import("agama.zig");
    _ = @import("derivative.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("taylor.zig");
}
