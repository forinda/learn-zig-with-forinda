//! ai: artificial intelligence from the ground up. Step 8: numbers by chance, and why averages settle down.
//! `zig build run` prints numbers. `zig build run -- dice`, `settle` and `bells` move until you press Ctrl+C.

const std = @import("std");
const integral = @import("integral.zig");
const sample = @import("sample.zig");
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, dice, settle, bells };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("dice, settle or bells\n");

    // The numbers in the page come from a fixed seed. The animations get a new one each time.
    var seed: u64 = 8;
    if (mode != .all) {
        init.io.random(std.mem.asBytes(&seed));
        try out.writeAll("\x1b[2J");
    }
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(random, out),
        .dice => try dice(init.io, random, out),
        .settle => try settle(init.io, random, out),
        .bells => try bells(init.io, random, out),
    }
}

fn all(random: std.Random, out: *std.Io.Writer) !void {
    // #region faces
    try out.writeAll("throws       1      2      3      4      5      6\n");
    for ([_]usize{ 10, 100, 1000, 1_000_000 }) |throws| {
        var faces: [6]f64 = @splat(0);
        for (0..throws) |_| faces[@as(usize, @intFromFloat(sample.die(random))) - 1] += 1;
        try out.print("{d:>7}", .{throws});
        for (faces) |count| try out.print("{d:>6.1}%", .{100 * count / @as(f64, @floatFromInt(throws))});
        try out.writeAll("\n");
    }
    // #endregion faces

    // #region root
    var list: [20_000]f64 = undefined;
    sample.averages(&list, random, sample.die, 1);
    const one = sample.describe(&list).deviation;
    try out.print("\n20,000 averages,       standard    {d:.3} /\ndice in each one      deviation    sqrt(dice)\n", .{one});
    for ([_]usize{ 1, 4, 16, 64, 256 }) |count| {
        sample.averages(&list, random, sample.die, count);
        try out.print("{d:>16} {d:>14.3} {d:>13.3}\n", .{
            count, sample.describe(&list).deviation, one / @sqrt(@as(f64, @floatFromInt(count))),
        });
    }
    // #endregion root
}

// #region dice
/// One throw after another, faster and faster: how large is each face's share?
fn dice(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var faces: [6]f64 = @splat(0);
        var throws: f64 = 0;
        while (throws < 20_000) {
            const more = @max(1, @floor(throws / 15));
            for (0..@intFromFloat(more)) |_| faces[@as(usize, @intFromFloat(sample.die(random))) - 1] += 1;
            throws += more;
            var plot: Plot = .init(.{ .left = 0.4, .right = 6.6, .low = 0, .high = 0.5 });
            for (faces, 1..) |count, face| bar(&plot, @as(f64, @floatFromInt(face)) - 0.35, @as(f64, @floatFromInt(face)) + 0.35, count / throws);
            plot.straight(0, 1.0 / 6.0, 0, '-');
            var name: [64]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} throws, and the line at a sixth", .{throws}) catch unreachable);
            try pause(io, out, 70);
        }
        try pause(io, out, 1500);
    }
}
// #endregion dice

// #region settle
/// The average of all throws so far, for three rows of throws, and two dotted lines that 95% of such rows stay between.
fn settle(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var plot: Plot = .init(.{ .left = 0, .right = 480, .low = 2, .high = 5 });
        for (1..481) |throws| {
            const x: f64 = @floatFromInt(throws);
            const away = 2 * 1.708 / @sqrt(x);
            plot.dot(x, 3.5 + away, '.');
            plot.dot(x, 3.5 - away, '.');
        }
        var sums: [3]f64 = @splat(0);
        for (1..481) |throws| {
            const x: f64 = @floatFromInt(throws);
            for (&sums, "abc") |*sum, mark| {
                sum.* += sample.die(random);
                plot.dot(x, sum.* / x, mark);
            }
            if (throws % 5 != 0) continue;
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "after {d} throws: {d:.3}, {d:.3} and {d:.3}", .{ throws, sums[0] / x, sums[1] / x, sums[2] / x }) catch unreachable);
            try pause(io, out, 50);
        }
        try pause(io, out, 1500);
    }
}
// #endregion settle

// #region bells
/// Averages of 1, 2, 4 and 8 dice, and the bell curve they come closer and closer to.
fn bells(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]usize{ 1, 2, 4, 8 }) |count| {
        const n: f64 = @floatFromInt(count);
        const width = 1.708 / @sqrt(n);
        var sums: [49]f64 = @splat(0); // 8 dice show 8 to 48
        var made: f64 = 0;
        while (made < 30_000) {
            const more = @max(1, @floor(made / 8));
            for (0..@intFromFloat(more)) |_| sums[@intFromFloat(@round(n * sample.average(random, sample.die, count)))] += 1;
            made += more;
            // As a density: a bar's share, divided by its width, so that all the bars together have the area 1.
            var plot: Plot = .init(.{ .left = 0.5, .right = 6.5, .low = 0, .high = 0.8 });
            for (sums, 0..) |times, sum| {
                const x = @as(f64, @floatFromInt(sum)) / n;
                bar(&plot, x - 0.4 / n, x + 0.4 / n, times / made * n);
            }
            for (0..385) |i| {
                const x = 0.5 + @as(f64, @floatFromInt(i)) / 64;
                plot.dot(x, integral.bell((x - 3.5) / width) / width, '*');
            }
            var name: [64]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} averages, dice in each: {d}", .{ made, count }) catch unreachable);
            try pause(io, out, 60);
        }
        try pause(io, out, 1200);
    };
}
// #endregion bells

/// A bar from 0 up to a height.
fn bar(plot: *Plot, left: f64, right: f64, height: f64) void {
    if (height == 0) return;
    for (0..33) |i| {
        const x = left + (right - left) * @as(f64, @floatFromInt(i)) / 32;
        plot.between(.{ x, 0 }, .{ x, @min(height, plot.window.high) }, '#');
    }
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
    _ = sample;
    _ = @import("agama.zig");
    _ = @import("derivative.zig");
    _ = @import("eigen.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("taylor.zig");
}
