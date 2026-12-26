//! ai: artificial intelligence from the ground up. Step 10: the numbers that make what you've seen most probable.
//! `zig build run` prints numbers. `zig build run -- coin`, `bell` and `line` move until you press Ctrl+C.

const std = @import("std");
const likelihood = @import("likelihood.zig");
const Bell = likelihood.Bell;
const Line = likelihood.Line;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, coin, bell, line };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("coin, bell or line\n");

    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .coin => try coin(init.io, random, out),
        .bell => try bell(init.io, out),
        .line => try line(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region coin
    try out.writeAll("7 heads, 3 tails   how probable        its ln\n");
    for ([_]f64{ 0.3, 0.5, 0.6, 0.7, 0.8, 0.9 }) |p| {
        const log = likelihood.coin(7, 3, p);
        try out.print("if heads has {d:.1} {d:>15.6} {d:>13.3}\n", .{ p, @exp(log), log });
    }
    // #endregion coin

    // #region many
    try out.writeAll("\n1400 of 2000        multiplied    ln added up\n");
    for ([_]f64{ 0.5, 0.7, 0.9 }) |p| {
        var product: f64 = 1;
        for (0..1400) |_| product *= p;
        for (0..600) |_| product *= 1 - p;
        try out.print("if heads has {d:.1} {d:>16} {d:>14.1}\n", .{ p, product, likelihood.coin(1400, 600, p) });
    }
    // #endregion many

    // #region bell
    const best: Bell = .best(&likelihood.mornings);
    try out.print("\nmornings: mean {d:.3}, deviation {d:.3}, ln {d:.3}\n", .{ best.mean, best.deviation, best.all(&likelihood.mornings) });
    var walker: Bell = .{ .mean = -3, .deviation = 3 };
    for (0..81) |i| {
        if (i % 20 == 0) try out.print("step {d:>2}: mean {d:>6.3}, deviation {d:.3}, ln {d:.3}\n", .{ i, walker.mean, walker.deviation, walker.all(&likelihood.mornings) });
        walker = walker.uphill(&likelihood.mornings, 0.4);
    }
    // #endregion bell

    // #region line
    try out.writeAll("\nline               squares    ln, with deviation 1\n");
    for ([_]Line{ .{ .w = 0, .b = 3 }, .{ .w = 1, .b = 0 }, .{ .w = 0.5, .b = 1 }, .{ .w = 0.6, .b = 1 } }) |one| {
        try out.print("{d:.1} x + {d:.0} {d:>16.2} {d:>17.3}\n", .{ one.w, one.b, one.squares(&likelihood.rides), one.log(&likelihood.rides, 1) });
    }
    // #endregion line
}

// #region coin-mode
/// A coin that shows heads in 70% of all throws. For every chance from 0 to 1: how probable are the throws so far? The
/// highest place is always drawn at the top.
fn coin(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var heads: f64 = 0;
        var tails: f64 = 0;
        for (0..200) |i| {
            if (random.float(f64) < 0.7) heads += 1 else tails += 1;
            if (i > 20 and i % 5 != 4) continue; // slowly at first, then five at a time
            const best = likelihood.bestCoin(heads, tails);
            var plot: Plot = .init(.{ .left = 0, .right = 1, .low = 0, .high = 1.1 });
            for (1..960) |k| {
                const p = @as(f64, @floatFromInt(k)) / 960;
                // With only heads or only tails so far, the top is at the very edge, and its height is 1.
                const top = if (heads == 0 or tails == 0) 0 else likelihood.coin(heads, tails, best);
                plot.dot(p, @exp(likelihood.coin(heads, tails, p) - top), '*');
            }
            plot.between(.{ best, 0 }, .{ best, 1 }, '|');
            var name: [64]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} heads, {d} tails: best {d:.3}", .{ heads, tails, best }) catch unreachable);
            try pause(io, out, if (i < 21) 350 else 120);
        }
        try pause(io, out, 1500);
    }
}
// #endregion coin-mode

// #region bell-mode
/// A bell walks uphill until it fits the mornings.
fn bell(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]Bell{ .{ .mean = -3, .deviation = 3 }, .{ .mean = 3.5, .deviation = 1 }, .{ .mean = 0, .deviation = 0.6 } }) |start| {
        var now = start;
        for (0..90) |i| {
            var plot: Plot = .init(.{ .left = -5, .right = 5, .low = -0.08, .high = 0.7 });
            for (0..961) |k| {
                const x = -5 + @as(f64, @floatFromInt(k)) / 96;
                plot.dot(x, @exp(now.log(x)), '*');
            }
            for (likelihood.mornings) |x| plot.dot(x, 0, 'o');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: mean {d:.2}, deviation {d:.2}, ln {d:.2}", .{
                i, now.mean, now.deviation, now.all(&likelihood.mornings),
            }) catch unreachable);
            now = now.uphill(&likelihood.mornings, 0.4);
            try pause(io, out, if (i == 0) 800 else 80);
        }
        try pause(io, out, 1500);
    };
}
// #endregion bell-mode

// #region line-mode
/// A line turns through the rides, and the distances to it get shorter and longer.
fn line(io: std.Io, out: *std.Io.Writer) !void {
    var time: f64 = 0;
    while (true) : (time += 0.06) {
        const now: Line = .{ .w = 0.58 + 0.5 * @sin(time), .b = 1.1 };
        var plot: Plot = .init(.{ .left = -0.5, .right = 7.5, .low = -0.5, .high = 7.5 });
        for (likelihood.rides) |p| plot.between(p, .{ p[0], now.w * p[0] + now.b }, ':');
        plot.straight(0, now.b, now.w, '*');
        for (likelihood.rides) |p| plot.dot(p[0], p[1], 'o');
        var name: [80]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "{d:.2} x + {d:.1}: squares {d:.2}, ln {d:.2}", .{
            now.w, now.b, now.squares(&likelihood.rides), now.log(&likelihood.rides, 1),
        }) catch unreachable);
        try pause(io, out, 60);
    }
}
// #endregion line-mode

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
    _ = likelihood;
    _ = @import("agama.zig");
    _ = @import("bayes.zig");
    _ = @import("derivative.zig");
    _ = @import("eigen.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("integral.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("sample.zig");
    _ = @import("taylor.zig");
}
