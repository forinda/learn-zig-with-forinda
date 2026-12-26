//! ai: artificial intelligence from the ground up. Step 12: a line and a plane through data.
//! `zig build run` prints numbers. `zig build run -- fit`, `outlier` and `valley` move until you press Ctrl+C.

const std = @import("std");
const regression = @import("regression.zig");
const sample = @import("sample.zig");
const Model = regression.Model;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, fit, outlier, valley };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("fit, outlier or valley\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .fit => try fit(init.io, random, out),
        .outlier => try outlier(init.io, out),
        .valley => try valley(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region exact
    var prng: std.Random.DefaultPrng = .init(12);
    var xs: [40][2]f64 = undefined;
    var ys: [40]f64 = undefined;
    regression.rides(prng.random(), &xs, &ys);
    const exact = Model(2).exact(&xs, &ys).?;
    try out.print("minutes = {d:.3} x km + {d:.4} x metres uphill + {d:.1}\n", .{ exact.weights[0], exact.weights[1], exact.bias });
    try out.print("off by about {d:.1} minutes\n\n", .{@sqrt(exact.loss(&xs, &ys))});
    try out.writeAll(" km  uphill  minutes   the model says\n");
    for (xs[0..5], ys[0..5]) |x, y| try out.print("{d:>3} {d:>7} {d:>8} {d:>16.0}\n", .{ x[0], x[1], y, exact.answer(x) });
    // #endregion exact

    // #region walk
    // The largest rates that don't fly away: with the inputs as they are, and scaled.
    const scale: regression.Scale(2) = .of(&xs);
    var scaled: [40][2]f64 = undefined;
    for (&scaled, xs) |*new, x| new.* = scale.apply(x);
    var plain: Model(2) = .{};
    var better: Model(2) = .{};
    try out.print("\nsteps    loss as they are    loss scaled    (the lowest is {d:.1})\n", .{exact.loss(&xs, &ys)});
    var done: usize = 0;
    for ([_]usize{ 1, 10, 100, 1000, 100_000 }) |steps| {
        while (done < steps) : (done += 1) {
            plain = plain.step(&xs, &ys, 7e-7);
            better = better.step(&scaled, &ys, 0.3);
        }
        try out.print("{d:>6} {d:>18.1} {d:>14.1}\n", .{ steps, plain.loss(&xs, &ys), better.loss(&scaled, &ys) });
    }
    try out.print("the bias after that: {d:.2}\n", .{plain.bias});
    // #endregion walk
}

// #region fit
/// A line walks downhill into a cloud of points, and the exact one waits for it, dotted.
fn fit(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var xs: [20][1]f64 = undefined;
        var ys: [20]f64 = undefined;
        const w = 3 * sample.uniform(random) - 1.5;
        for (&xs, &ys) |*x, *y| {
            x[0] = 7 * sample.uniform(random) - 3.5;
            y.* = w * x[0] + 0.7 * sample.normal(random);
        }
        const exact = Model(1).exact(&xs, &ys).?;
        var model: Model(1) = .{ .weights = .{-w}, .bias = 3 };
        for (0..60) |i| {
            var plot: Plot = .init(.{});
            plot.straight(0, exact.bias, exact.weights[0], '.');
            plot.straight(0, model.bias, model.weights[0], '*');
            for (xs, ys) |x, y| plot.dot(x[0], y, 'o');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: {d:.2} x + {d:.2}, loss {d:.3}, lowest {d:.3}", .{
                i, model.weights[0], model.bias, model.loss(&xs, &ys), exact.loss(&xs, &ys),
            }) catch unreachable);
            model = model.step(&xs, &ys, 0.04);
            try pause(io, out, 90);
        }
        try pause(io, out, 1200);
    }
}
// #endregion fit

// #region outlier
/// One of eight points wanders up and down, and pulls the line along.
fn outlier(io: std.Io, out: *std.Io.Writer) !void {
    var time: f64 = 0;
    while (true) : (time += 0.07) {
        var xs: [8][1]f64 = undefined;
        var ys = [_]f64{ -1.6, -1.4, -0.7, -0.5, 0.2, 0.4, 1.2, 0 };
        for (&xs, 0..) |*x, i| x[0] = @as(f64, @floatFromInt(i)) - 3.5;
        ys[7] = 1.5 - 2.3 * @cos(time);
        const exact = Model(1).exact(&xs, &ys).?;
        var plot: Plot = .init(.{});
        plot.straight(0, exact.bias, exact.weights[0], '*');
        for (xs, ys) |x, y| plot.dot(x[0], y, 'o');
        plot.dot(xs[7][0], ys[7], '@');
        var name: [80]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "the last point at {d:>5.2}: {d:.2} x + {d:.2}", .{ ys[7], exact.weights[0], exact.bias }) catch unreachable);
        try pause(io, out, 60);
    }
}
// #endregion outlier

// #region valley
/// A map of the loss, seen from its lowest place: the weight to the right, the bias upwards. First with inputs around 2, then with
/// scaled ones.
fn valley(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_][2]f64{ .{ 2, 1 }, .{ 0, 1 } }) |inputs| {
        const mean = inputs[0];
        const square = mean * mean + inputs[1] * inputs[1]; // the average of x²
        // The steepest bend decides about the rate. Here it's half of the largest one that doesn't fly away.
        const steepest = square + 1 + @sqrt((square - 1) * (square - 1) + 4 * mean * mean);
        const rate = 1 / steepest;
        var w: f64 = 3;
        var b: f64 = 3;
        var trail: Plot = .init(.{});
        for (&trail.cells, 0..) |*cells, l| for (cells, 0..) |*cell, c| {
            const x = @as(f64, @floatFromInt(c)) / 6 - 4;
            const y = 4 - @as(f64, @floatFromInt(l)) / 2;
            const loss = square * x * x + 2 * mean * x * y + y * y;
            const ring: usize = @intFromFloat(2 * @sqrt(loss));
            cell.* = if (ring % 2 == 0) '.' else ' ';
        };
        for (0..30) |i| {
            trail.dot(w, b, '*');
            var plot = trail;
            plot.dot(w, b, 'O');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{s}, step {d}: still {d:.4} above the lowest place", .{
                if (mean == 0) "scaled" else "as they are", i, square * w * w + 2 * mean * w * b + b * b,
            }) catch unreachable);
            const slope_w = 2 * (square * w + mean * b);
            const slope_b = 2 * (mean * w + b);
            w -= rate * slope_w;
            b -= rate * slope_b;
            try pause(io, out, 220);
        }
        try pause(io, out, 1200);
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
    _ = @import("agama.zig");
    _ = @import("bayes.zig");
    _ = @import("confidence.zig");
    _ = @import("derivative.zig");
    _ = @import("eigen.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("integral.zig");
    _ = @import("likelihood.zig");
    _ = @import("mail.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("taylor.zig");
    _ = @import("words.zig");
}
