//! ai: artificial intelligence from the ground up. Step 17: when one answer is rare.
//! `zig build run` prints numbers. `zig build run -- stream`, `line` and `curve` move until you press Ctrl+C.

const std = @import("std");
const rare = @import("rare.zig");
const sample = @import("sample.zig");
const Counts = rare.Counts;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, stream, line, curve };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("stream, line or curve\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .stream => try stream(init.io, random, out),
        .line => try line(init.io, random, out),
        .curve => try curve(init.io, random, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region lines
    var prng: std.Random.DefaultPrng = .init(17);
    var scores: [10_000]f64 = undefined;
    var answers: [10_000]bool = undefined;
    rare.payments(prng.random(), 0.01, &scores, &answers);

    try out.writeAll("yes above   caught   missed   alarms   accuracy   precision   recall     F1\n");
    for ([_]f64{ 0.01, 0.05, 0.1, 0.2, 0.35, 0.5, 0.8, 0.95, 1 }) |at| {
        const counts: Counts = .of(&scores, &answers, at);
        try out.print("{d:>9} {d:>8} {d:>8} {d:>8} {d:>9.1}% {d:>10.1}% {d:>7.1}% {d:>6.2}\n", .{
            at,                      counts.caught,            counts.missed,         counts.alarms,
            100 * counts.accuracy(), 100 * counts.precision(), 100 * counts.recall(), counts.f1(),
        });
    }
    try out.print("a fraud scores higher than a good payment in {d:.1}% of all pairs\n", .{100 * rare.area(&scores, &answers)});
    // #endregion lines

    // #region cost
    try out.writeAll("\na miss costs   an alarm costs   cheapest line   caught   alarms\n");
    for ([_]f64{ 1, 5, 20, 100 }) |miss| {
        const found = rare.cheapest(&scores, &answers, miss, 1);
        const counts: Counts = .of(&scores, &answers, found.line);
        try out.print("{d:>12} {d:>16} {d:>15.2} {d:>8} {d:>8}\n", .{ miss, 1, found.line, counts.caught, counts.alarms });
    }
    // #endregion cost

    // #region rare
    // The same model, but fraud gets rarer and rarer. The line is always at a half.
    try out.writeAll("\nfraud      always no   the model   precision   recall\n");
    for ([_]f64{ 0.5, 0.1, 0.01, 0.002 }) |part| {
        var many: [100_000]f64 = undefined;
        var truth: [100_000]bool = undefined;
        rare.payments(prng.random(), part, &many, &truth);
        const counts: Counts = .of(&many, &truth, 0.5);
        const never: Counts = .of(&many, &truth, 1);
        try out.print("{d:>4.1}% {d:>12.1}% {d:>10.1}% {d:>10.1}% {d:>7.1}%\n", .{
            100 * part, 100 * never.accuracy(), 100 * counts.accuracy(), 100 * counts.precision(), 100 * counts.recall(),
        });
    }
    // #endregion rare
}

// #region stream
/// One payment after the other. All are counted, and the share of right answers looks great from the start.
fn stream(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var model: Counts = .{};
        var never: Counts = .{};
        var plot: Plot = .{};
        for (0..17 * 49) |i| {
            var score: [1]f64 = undefined;
            var answer: [1]bool = undefined;
            rare.payments(random, 0.03, &score, &answer);
            inline for (.{ &model, &never }, .{ 0.3, 1 }) |counts, at| {
                const one: Counts = .of(&score, &answer, at);
                inline for (@typeInfo(Counts).@"struct".field_names) |field| @field(counts, field) += @field(one, field);
            }
            plot.cells[i / 49][i % 49] = if (answer[0]) (if (score[0] > 0.3) 'F' else '!') else (if (score[0] > 0.3) 'x' else '.');
            var name: [120]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "F caught {d}, ! missed {d}, x alarm {d}. Right: {d:.1}%, always no: {d:.1}%", .{
                model.caught, model.missed, model.alarms, 100 * model.accuracy(), 100 * never.accuracy(),
            }) catch unreachable);
            try pause(io, out, 25);
        }
        try pause(io, out, 2500);
    }
}
// #endregion stream

// #region line
/// The line between no and yes moves through two heaps of scores. '#' are frauds, and 'o' good payments.
fn line(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var seen: [400]f64 = undefined;
        var answers: [400]bool = undefined;
        for (&seen, &answers, 0..) |*x, *yes, i| {
            yes.* = i % 5 == 0;
            x.* = @as(f64, if (yes.*) 1.3 else -1) + sample.normal(random);
        }
        for (0..100) |i| {
            const at = 3 * @cos(@as(f64, @floatFromInt(i)) * std.math.pi / 50);
            var plot: Plot = .init(.{ .low = 0, .high = 16 });
            var heaps: [49]f64 = @splat(0);
            for ([_]bool{ true, false }) |kind| for (seen, answers) |x, yes| if (yes == kind) {
                const column: usize = @intFromFloat(std.math.clamp(6 * (x + 4), 0, 48));
                plot.dot(@as(f64, @floatFromInt(column)) / 6 - 4, heaps[column] / 2, if (yes) '#' else 'o');
                heaps[column] += 1;
            };
            for (0..17) |l| plot.dot(at, @floatFromInt(l), '|');
            const counts: Counts = .of(&seen, &answers, at);
            var name: [100]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "yes to the right of it: precision {d:.0}%, recall {d:.0}%, F1 {d:.2}", .{ 100 * counts.precision(), 100 * counts.recall(), counts.f1() }) catch unreachable);
            try pause(io, out, 90);
        }
    }
}
// #endregion line

// #region curve
/// Every line gives one point: false alarms to the right, frauds found upwards. A better model bulges further to the top left.
fn curve(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 0, 0.5, 1, 2, 3 }) |apart| {
        var seen: [600]f64 = undefined;
        var answers: [600]bool = undefined;
        for (&seen, &answers, 0..) |*x, *yes, i| {
            yes.* = i % 3 == 0;
            x.* = @as(f64, if (yes.*) apart else 0) + sample.normal(random);
        }
        var plot: Plot = .init(.{ .left = 0, .right = 1, .low = 0, .high = 1 });
        for (0..49) |i| plot.dot(@as(f64, @floatFromInt(i)) / 48, @as(f64, @floatFromInt(i)) / 48, '.');
        for (0..61) |i| {
            const counts: Counts = .of(&seen, &answers, 6 - @as(f64, @floatFromInt(i)) * 0.15);
            plot.dot(@as(f64, @floatFromInt(counts.alarms)) / 400, counts.recall(), '*');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} deviations apart: area {d:.2}", .{ apart, rare.area(&seen, &answers) }) catch unreachable);
            try pause(io, out, 30);
        }
        try pause(io, out, 1200);
    };
}
// #endregion curve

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
    _ = @import("rare.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("split.zig");
    _ = @import("taylor.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
