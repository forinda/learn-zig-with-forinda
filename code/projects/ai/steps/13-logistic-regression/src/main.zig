//! ai: artificial intelligence from the ground up. Step 13: yes or no, from one neuron.
//! `zig build run` prints numbers. `zig build run -- curve`, `border` and `stuck` move until you press Ctrl+C.

const std = @import("std");
const logistic = @import("logistic.zig");
const Scale = @import("regression.zig").Scale;
const sample = @import("sample.zig");
const Model = logistic.Model;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, curve, border, stuck };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("curve, border or stuck\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .curve => try curve(init.io, random, out),
        .border => try border(init.io, random, out),
        .stuck => try stuck(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region learn
    var prng: std.Random.DefaultPrng = .init(13);
    var xs: [200][2]f64 = undefined;
    var sprinters: [200]bool = undefined;
    logistic.riders(prng.random(), &xs, &sprinters);
    const scale: Scale(2) = .of(&xs);
    var scaled: [200][2]f64 = undefined;
    for (&scaled, xs) |*new, x| new.* = scale.apply(x);

    try out.writeAll("steps    loss    right\n");
    var model: Model(2) = .{};
    for (0..1001) |i| {
        if (i == 0 or i == 1 or i == 10 or i == 100 or i == 1000) {
            try out.print("{d:>5} {d:>7.3} {d:>7.1}%\n", .{ i, model.loss(&scaled, &sprinters), 100 * model.right(&scaled, &sprinters) });
        }
        model = model.step(&scaled, &sprinters, 0.5);
    }
    try out.print("weights: {d:.2} for kg, {d:.2} for watts, bias {d:.2}\n\n", .{ model.weights[0], model.weights[1], model.bias });

    try out.writeAll("  kg   watts    a sprinter?\n");
    for ([_][2]f64{ .{ 60, 900 }, .{ 70, 1150 }, .{ 75, 1150 }, .{ 70, 1300 }, .{ 85, 1500 } }) |rider| {
        try out.print("{d:>4} {d:>7} {d:>13.1}%\n", .{ rider[0], rider[1], 100 * model.chance(scale.apply(rider)) });
    }
    // #endregion learn

    // #region sure
    try out.writeAll("\nit's a yes, and   the chance   slope of the     slope of\nthe score is      is           squared mistake  minus ln\n");
    for ([_]f64{ -8, -4, -2, 0, 2, 4 }) |z| {
        const p = logistic.sigmoid(z);
        try out.print("{d:>5} {d:>19.5} {d:>16.5} {d:>14.5}\n", .{ z, p, 2 * (p - 1) * p * (1 - p), p - 1 });
    }
    // #endregion sure
}

// #region curve
/// One input: the curve learns where no turns into yes.
fn curve(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var xs: [24][1]f64 = undefined;
        var answers: [24]bool = undefined;
        for (&xs, &answers, 0..) |*x, *yes, i| {
            yes.* = i % 2 == 0;
            x[0] = @as(f64, if (yes.*) 1.4 else -1.2) + sample.normal(random);
        }
        var model: Model(1) = .{ .weights = .{-1.5}, .bias = 1 };
        for (0..90) |i| {
            var plot: Plot = .init(.{ .left = -4, .right = 4, .low = -0.1, .high = 1.1 });
            for (0..385) |k| {
                const x = -4 + @as(f64, @floatFromInt(k)) / 48;
                plot.dot(x, model.chance(.{x}), '*');
            }
            for (xs, answers) |x, yes| plot.dot(x[0], if (yes) 1 else 0, if (yes) 'y' else 'n');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: loss {d:.3}, right {d:.0}%", .{ i, model.loss(&xs, &answers), 100 * model.right(&xs, &answers) }) catch unreachable);
            model = model.step(&xs, &answers, 0.3);
            try pause(io, out, 80);
        }
        try pause(io, out, 1200);
    }
}
// #endregion curve

// #region border
/// Two inputs: the border between sprinters and climbers turns until it lies between them. '.' is where the model says sprinter.
fn border(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var xs: [60][2]f64 = undefined;
        var sprinters: [60]bool = undefined;
        logistic.riders(random, &xs, &sprinters);
        const scale: Scale(2) = .of(&xs);
        for (&xs) |*x| x.* = scale.apply(x.*);
        var model: Model(2) = .{ .weights = .{ 1, -2 }, .bias = 1 };
        for (0..80) |i| {
            var plot: Plot = .init(.{ .left = -3, .right = 3, .low = -3, .high = 3 });
            for (&plot.cells, 0..) |*cells, l| for (cells, 0..) |*cell, c| {
                const place = [_]f64{ @as(f64, @floatFromInt(c)) / 8 - 3, 3 - @as(f64, @floatFromInt(l)) * 0.375 };
                cell.* = if (model.score(place) > 0) '.' else ' ';
            };
            for (xs, sprinters) |x, sprinter| plot.dot(x[0], x[1], if (sprinter) 'S' else 'c');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: loss {d:.3}, right {d:.0}%", .{ i, model.loss(&xs, &sprinters), 100 * model.right(&xs, &sprinters) }) catch unreachable);
            model = model.step(&xs, &sprinters, 0.4);
            try pause(io, out, 90);
        }
        try pause(io, out, 1200);
    }
}
// #endregion border

// #region stuck
/// The model is sure of a no, and it's a yes. Two scores walk downhill: 'L' on minus ln, 'Q' on the squared mistake.
fn stuck(io: std.Io, out: *std.Io.Writer) !void {
    while (true) {
        var log: f64 = -6;
        var square: f64 = -6;
        for (0..70) |i| {
            var plot: Plot = .init(.{ .left = -7, .right = 5, .low = 0, .high = 6.4 });
            for (0..577) |k| {
                const z = -7 + @as(f64, @floatFromInt(k)) / 48;
                plot.dot(z, logistic.cost(z, true), '.');
                plot.dot(z, 4 * squared(z), ':'); // drawn four times as high
            }
            plot.dot(log, logistic.cost(log, true), 'L');
            plot.dot(square, 4 * squared(square), 'Q');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: ln says {d:.1}%, squares say {d:.1}%", .{ i, 100 * logistic.sigmoid(log), 100 * logistic.sigmoid(square) }) catch unreachable);
            const p = logistic.sigmoid(square);
            square -= 0.3 * 2 * (p - 1) * p * (1 - p);
            log -= 0.3 * (logistic.sigmoid(log) - 1);
            try pause(io, out, 90);
        }
        try pause(io, out, 1200);
    }
}

fn squared(z: f64) f64 {
    const away = logistic.sigmoid(z) - 1;
    return away * away;
}
// #endregion stuck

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
    _ = @import("taylor.zig");
    _ = @import("words.zig");
}
