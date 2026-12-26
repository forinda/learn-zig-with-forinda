//! ai: artificial intelligence from the ground up. Step 9: what evidence does to a belief.
//! `zig build run` prints numbers. `zig build run -- riders`, `again` and `mail` move until you press Ctrl+C.

const std = @import("std");
const bayes = @import("bayes.zig");
const mails = @import("mail.zig").mails;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, riders, again, mail };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("riders, again or mail\n");

    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .riders => try riders(init.io, random, out),
        .again => try again(init.io, random, out),
        .mail => try mail(init.io, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    // #region doping
    try out.writeAll("doped before    after an alarm    after a second one\n");
    for ([_]f64{ 0.001, 0.01, 0.1, 0.5 }) |before| {
        const once = bayes.after(before, 0.9, 0.05);
        try out.print("{d:>11.1}% {d:>16.1}% {d:>20.1}%\n", .{ 100 * before, 100 * once, 100 * bayes.after(once, 0.9, 0.05) });
    }
    // #endregion doping

    // #region mails
    // Two of each three mails to learn from, and the third to test with.
    var filter: bayes.Filter = .{};
    for (mails, 0..) |one, i| if (i % 3 != 2) filter.learn(one);

    try out.writeAll("\nword       weight\n");
    for ([_][]const u8{ "click", "money", "free", "your", "the", "ride", "race" }) |word| try out.print("{s:<8} {d:>8.2}\n", .{ word, filter.weight(word) });

    try out.writeAll("\nspam?   mails it has never seen\n");
    var right: usize = 0;
    var tested: usize = 0;
    for (mails, 0..) |one, i| {
        if (i % 3 != 2) continue;
        const chance = filter.chance(one.text);
        const good = (chance > 0.5) == one.spam;
        try out.print("{d:>5.1}%  {s}{s}\n", .{ 100 * chance, one.text, if (good) "" else "   <- wrong" });
        tested += 1;
        if (good) right += 1;
    }
    try out.print("{d} of {d} right\n", .{ right, tested });
    // #endregion mails
}

// #region riders
/// 833 riders walk through the test: '.' clean, '?' a false alarm, 'D' doped and caught, 'm' doped and missed.
fn riders(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var plot: Plot = .{};
        var alarms: [2]f64 = .{ 0, 0 };
        for (&plot.cells) |*cells| for (cells) |*cell| {
            const doped = random.float(f64) < 0.01;
            const alarm = random.float(f64) < @as(f64, if (doped) 0.9 else 0.05);
            if (alarm) alarms[@intFromBool(doped)] += 1;
            cell.* = if (doped) (if (alarm) 'D' else 'm') else if (alarm) '?' else '.';
            if (!alarm) continue;
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} alarms, {d} of them doped: {d:.0}%", .{
                alarms[0] + alarms[1], alarms[1], 100 * alarms[1] / (alarms[0] + alarms[1]),
            }) catch unreachable);
            try pause(io, out, 120);
        };
        try pause(io, out, 2500);
    }
}
// #endregion riders

// #region again
/// One rider is tested again and again. The belief that they're doped goes up with each alarm, and down without.
fn again(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]bool{ true, false }) |doped| {
        var plot: Plot = .init(.{ .left = 0, .right = 12, .low = 0, .high = 1 });
        var belief: f64 = 0.01;
        plot.dot(0, belief, 'O');
        for (1..13) |i| {
            const alarm = random.float(f64) < @as(f64, if (doped) 0.9 else 0.05);
            const next = if (alarm) bayes.after(belief, 0.9, 0.05) else bayes.after(belief, 0.1, 0.95);
            const x: f64 = @floatFromInt(i);
            plot.between(.{ x - 1, belief }, .{ x, next }, '*');
            plot.dot(x, next, if (alarm) '!' else 'o');
            belief = next;
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "a {s} rider, test {d}: {s}, so {d:.2}%", .{
                if (doped) "doped" else "clean", i, if (alarm) "alarm" else "nothing", 100 * belief,
            }) catch unreachable);
            try pause(io, out, 500);
        }
        try pause(io, out, 1200);
    };
}
// #endregion again

// #region mail
/// Reads the mails that were kept for the test, word by word. Each word pushes to the left, real, or to the right, spam.
fn mail(io: std.Io, out: *std.Io.Writer) !void {
    var filter: bayes.Filter = .{};
    for (mails, 0..) |one, i| if (i % 3 != 2) filter.learn(one);
    while (true) for (0..20) |k| {
        const one = mails[(k * 7 % 20) * 3 + 2]; // real ones and spam mixed
        var plot: Plot = .init(.{ .left = -8, .right = 8, .low = -16, .high = 0.5 });
        var sum = @log(filter.mails[1] / filter.mails[0]);
        var words = std.mem.tokenizeScalar(u8, one.text, ' ');
        var line: f64 = -1;
        while (words.next()) |word| : (line -= 1) {
            const next = sum + filter.weight(word);
            plot.between(.{ sum, line }, .{ next, line }, '=');
            plot.dot(next, line, if (next > sum) '>' else '<');
            plot.text(-8, line, word);
            sum = next;
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d:.1}% spam", .{100 * bayes.fromLogOdds(sum)}) catch unreachable);
            try pause(io, out, 350);
        }
        try pause(io, out, 1500);
    };
}
// #endregion mail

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
    _ = bayes;
    _ = @import("agama.zig");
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
