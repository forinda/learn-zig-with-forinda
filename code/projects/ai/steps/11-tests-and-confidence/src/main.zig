//! ai: artificial intelligence from the ground up. Step 11: how sure you can be of a result.
//! `zig build run` prints numbers. `zig build run -- again`, `cover`, `luck` and `tries` move until you press Ctrl+C.

const std = @import("std");
const confidence = @import("confidence.zig");
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, again, cover, luck, tries };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("again, cover, luck or tries\n");

    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .again => try again(init.io, random, out),
        .cover => try cover(init.io, random, out),
        .luck => try luck(init.io, random, out),
        .tries => try tries(init.io, random, out),
    }
}

// #region data
/// How two filters did on the same 500 mails: 440 right for both, 20 only for the new one, 10 only for the old one, and 30 for
/// neither.
const new_one = parts(&.{ .{ 440, 1 }, .{ 20, 1 }, .{ 10, 0 }, .{ 30, 0 } });
const old_one = parts(&.{ .{ 440, 1 }, .{ 20, 0 }, .{ 10, 1 }, .{ 30, 0 } });
const differences = parts(&.{ .{ 440, 0 }, .{ 20, 1 }, .{ 10, -1 }, .{ 30, 0 } });

fn parts(comptime runs: []const struct { usize, f64 }) [500]f64 {
    @setEvalBranchQuota(10_000);
    var list: [500]f64 = undefined;
    var from: usize = 0;
    for (runs) |run| {
        @memset(list[from..][0..run[0]], run[1]);
        from += run[0];
    }
    return list;
}
// #endregion data

fn all(out: *std.Io.Writer) !void {
    var prng: std.Random.DefaultPrng = .init(11);
    const random = prng.random();

    // #region compare
    var scratch: [10_000]f64 = undefined;
    try out.writeAll("500 mails        measured     95% interval\n");
    for ([_][]const u8{ "the new one", "the old one", "difference" }, [_][]const f64{ &new_one, &old_one, &differences }) |name, numbers| {
        var mean: f64 = 0;
        for (numbers) |x| mean += x / 500;
        const interval = confidence.bootstrap(random, numbers, &scratch);
        try out.print("{s:<14} {d:>9.1}%  {d:>5.1}% to {d:>4.1}%\n", .{ name, 100 * mean, 100 * interval.low, 100 * interval.high });
    }
    try out.print("as far apart by luck alone: {d:.1}%\n", .{100 * confidence.luck(random, &differences, 10_000)});

    // The same shares, with ten times as many mails.
    var many: [5000]f64 = undefined;
    for (&many, 0..) |*d, i| d.* = differences[i % 500];
    const interval = confidence.bootstrap(random, &many, scratch[0..2000]);
    try out.print("with 5000 mails, the difference is {d:.1}% to {d:.1}%\n", .{ 100 * interval.low, 100 * interval.high });
    // #endregion compare

    // #region tries
    try out.writeAll("\nfilters tried    the best one seems to have\n");
    for ([_]usize{ 1, 5, 20, 100 }) |count| {
        // All of them are right in 90% of all cases. The average of 200 such contests:
        var sum: f64 = 0;
        for (0..200) |_| {
            var best: f64 = 0;
            var answers: [500]f64 = undefined;
            for (0..count) |_| best = @max(best, confidence.trial(random, &answers, 0.9));
            sum += best;
        }
        try out.print("{d:>13} {d:>28.1}%\n", .{ count, 100 * sum / 200 });
    }
    // #endregion tries
}

// #region again
/// 50 answers, 45 of them right. They're drawn again and again, and the picture counts how many are right each time.
fn again(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var answers: [50]f64 = @splat(1);
    @memset(answers[45..], 0);
    while (true) {
        var counts: [51]f64 = @splat(0);
        var made: f64 = 0;
        while (made < 5000) {
            const more = @max(1, @floor(made / 12));
            var last: f64 = 0;
            for (0..@intFromFloat(more)) |_| {
                last = 50 * confidence.redraw(random, &answers);
                counts[@intFromFloat(@round(last))] += 1;
            }
            made += more;
            var plot: Plot = .init(.{ .left = 32.5, .right = 50.5, .low = 0, .high = 0.3 });
            for (counts, 0..) |count, i| {
                const x: f64 = @floatFromInt(i);
                bar(&plot, x - 0.3, x + 0.3, count / made, '#');
            }
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "drawn {d} times, the last one had {d:.0} right of 50", .{ made, last }) catch unreachable);
            try pause(io, out, 90);
        }
        try pause(io, out, 1500);
    }
}
// #endregion again

// #region cover
/// 48 test sets with 200 mails each, for a filter that's right in 90% of all cases. Each gives an interval. 'x' marks those
/// without the truth.
fn cover(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var plot: Plot = .init(.{ .left = 0, .right = 48, .low = 0.8, .high = 1 });
        var missed: usize = 0;
        for (1..49) |i| {
            var answers: [200]f64 = undefined;
            const share = confidence.trial(random, &answers, 0.9);
            var scratch: [400]f64 = undefined;
            const interval = confidence.bootstrap(random, &answers, &scratch);
            const x: f64 = @floatFromInt(i);
            const good = interval.holds(0.9);
            if (!good) missed += 1;
            plot.between(.{ x, interval.low }, .{ x, interval.high }, if (good) ':' else 'x');
            plot.dot(x, share, 'o');
            plot.straight(0, 0.9, 0, '-');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} test sets, {d} intervals without the truth, 90%", .{ i, missed }) catch unreachable);
            try pause(io, out, 200);
        }
        try pause(io, out, 2000);
    }
}
// #endregion cover

// #region luck-mode
/// The differences of the two filters, each turned round by the throw of a coin. How often are they as far apart as in truth?
fn luck(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var counts: [61]f64 = @splat(0); // -30 to 30
        var made: f64 = 0;
        var as_far: f64 = 0;
        while (made < 5000) {
            const more = @max(1, @floor(made / 12));
            for (0..@intFromFloat(more)) |_| {
                var sum: f64 = 0;
                for (differences) |d| sum += if (random.boolean()) d else -d;
                counts[@intFromFloat(sum + 30)] += 1;
                if (@abs(sum) >= 10) as_far += 1;
            }
            made += more;
            var plot: Plot = .init(.{ .left = -24, .right = 24, .low = 0, .high = 0.18 });
            for (counts, 0..) |count, i| {
                const x = @as(f64, @floatFromInt(i)) - 30;
                bar(&plot, x - 0.4, x + 0.4, count / made, if (@abs(x) >= 10) 'X' else '#');
            }
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} rounds of luck, 10 or more apart in {d:.1}%", .{ made, 100 * as_far / made }) catch unreachable);
            try pause(io, out, 90);
        }
        try pause(io, out, 1500);
    }
}
// #endregion luck-mode

// #region tries-mode
/// 48 filters, and all of them are right in 90% of all cases. On the same kind of test, one looks better than the others.
fn tries(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var plot: Plot = .init(.{ .left = 0, .right = 48, .low = 0.86, .high = 0.94 });
        plot.straight(0, 0.9, 0, '-');
        var best: f64 = 0;
        for (1..49) |i| {
            var answers: [500]f64 = undefined;
            const share = confidence.trial(random, &answers, 0.9);
            const x: f64 = @floatFromInt(i);
            if (share > best) best = share;
            plot.dot(x, best, '=');
            plot.dot(x, share, if (share == best) 'O' else 'o');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} filters tried, the best has {d:.1}%", .{ i, 100 * best }) catch unreachable);
            try pause(io, out, 150);
        }
        try pause(io, out, 2000);
    }
}
// #endregion tries-mode

/// A bar from 0 up to a height.
fn bar(plot: *Plot, left: f64, right: f64, height: f64, mark: u8) void {
    if (height == 0) return;
    for (0..17) |i| {
        const x = left + (right - left) * @as(f64, @floatFromInt(i)) / 16;
        plot.between(.{ x, 0 }, .{ x, @min(height, plot.window.high) }, mark);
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
    _ = confidence;
    _ = @import("agama.zig");
    _ = @import("bayes.zig");
    _ = @import("derivative.zig");
    _ = @import("eigen.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("integral.zig");
    _ = @import("likelihood.zig");
    _ = @import("matrix.zig");
    _ = @import("plot.zig");
    _ = @import("sample.zig");
    _ = @import("taylor.zig");
}
