//! ai: artificial intelligence from the ground up. Step 14: data in three parts.
//! `zig build run` prints numbers. `zig build run -- deal`, `near` and `turns` move until you press Ctrl+C.

const std = @import("std");
const split = @import("split.zig");
const Row = split.Row;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, deal, near, turns };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("deal, near or turns\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .deal => try deal(init.io, random, out),
        .near => try near(init.io, random, out),
        .turns => try turns(init.io, random, out),
    }
}

const sizes = [_]usize{ 1, 3, 7, 15, 31, 61, 121 };

fn all(out: *std.Io.Writer) !void {
    // #region choose
    var prng: std.Random.DefaultPrng = .init(14);
    const random = prng.random();
    var rows: [300]Row = undefined;
    split.moons(random, &rows);
    var order: [300]usize = undefined;
    const parts = split.split(random, &order);

    try out.writeAll("neighbours    on what it learned    on what it's chosen with\n");
    var best: usize = 1;
    var best_share: f64 = 0;
    for (sizes) |k| {
        const share = split.right(&rows, parts.learn, k, parts.choose);
        try out.print("{d:>10} {d:>19.1}% {d:>26.1}%\n", .{ k, 100 * split.right(&rows, parts.learn, k, parts.learn), 100 * share });
        if (share > best_share) {
            best = k;
            best_share = share;
        }
    }
    try out.print("chosen: {d}. On the last part, once: {d:.1}%\n", .{ best, 100 * split.right(&rows, parts.learn, best, parts.report) });
    // #endregion choose

    // #region turns
    try out.writeAll("\nneighbours    five turns                             mean\n");
    const known = order[0..240]; // the last part stays out of it
    for (sizes) |k| {
        var results: [5]f64 = undefined;
        split.turns(&rows, known, k, &results);
        try out.print("{d:>10}   ", .{k});
        var mean: f64 = 0;
        for (results) |result| {
            try out.print("{d:>6.1}%", .{100 * result});
            mean += result / 5;
        }
        try out.print("{d:>8.1}%\n", .{100 * mean});
    }
    // #endregion turns

    // #region leak
    // Every row is in the table twice, as if somebody had pasted it together from two lists.
    var twice: [600]Row = undefined;
    @memcpy(twice[0..300], &rows);
    @memcpy(twice[300..], &rows);
    var more: [600]usize = undefined;
    const leaky = split.split(random, &more);
    var fresh: [2000]Row = undefined;
    split.moons(random, &fresh);
    var share: f64 = 0;
    for (fresh) |row| {
        if ((split.near(&twice, leaky.learn, 1, row.x) > 0.5) == row.yes) share += 1.0 / 2000.0;
    }
    try out.print("\nwith every row twice, 1 neighbour: {d:.1}% on the last part, {d:.1}% on fresh rows\n", .{
        100 * split.right(&twice, leaky.learn, 1, leaky.report), 100 * share,
    });
    // #endregion leak
}

// #region deal
/// 48 rows in their order, 24 yes and 24 no. They're shuffled and dealt out to three parts, one after the other.
fn deal(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var order: [48]usize = undefined;
        const parts = split.split(random, &order);
        var plot: Plot = .{};
        for (0..48) |i| plot.cells[1][i] = if (i < 24) 'y' else 'n';
        for ([_][]const usize{ parts.learn, parts.choose, parts.report }, [_][]const u8{ "learn", "choose", "report" }, [_]usize{ 5, 9, 13 }) |part, name, line| {
            @memcpy(plot.cells[line][0..name.len], name);
            for (part, 0..) |row, i| {
                plot.cells[1][row] = '.';
                plot.cells[2][row] = '|';
                plot.cells[line][10 + i] = if (row < 24) 'y' else 'n';
                try show(out, plot, "all rows, first every yes and then every no");
                plot.cells[2][row] = ' ';
                try pause(io, out, 130);
            }
        }
        try pause(io, out, 1500);
    }
}
// #endregion deal

// #region near
/// The map of what the neighbours say, with more and more of them. '.' is where most are a yes.
fn near(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var rows: [200]Row = undefined;
        split.moons(random, &rows);
        var order: [200]usize = undefined;
        const parts = split.split(random, &order);
        for (sizes[0..6]) |k| {
            var plot: Plot = .init(.{ .left = -2.4, .right = 2.4, .low = -1.6, .high = 1.6 });
            for (&plot.cells, 0..) |*cells, l| for (cells, 0..) |*cell, c| {
                const place = [_]f64{ @as(f64, @floatFromInt(c)) / 10 - 2.4, 1.6 - @as(f64, @floatFromInt(l)) / 5 };
                cell.* = if (split.near(&rows, parts.learn, k, place) > 0.5) '.' else ' ';
            };
            for (parts.learn) |i| plot.dot(rows[i].x[0], rows[i].x[1], if (rows[i].yes) 'Y' else 'n');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} neighbours: {d:.0}% right on what it knows, {d:.0}% on others", .{
                k, 100 * split.right(&rows, parts.learn, k, parts.learn), 100 * split.right(&rows, parts.learn, k, parts.choose),
            }) catch unreachable);
            try pause(io, out, 1300);
        }
    }
}
// #endregion near

// #region turns-mode
/// Five turns: each time, another piece is asked, and the others are there to learn from.
fn turns(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var rows: [150]Row = undefined;
        split.moons(random, &rows);
        var order: [150]usize = undefined;
        _ = split.split(random, &order);
        var results: [5]f64 = undefined;
        split.turns(&rows, &order, 15, &results);
        var plot: Plot = .{};
        var mean: f64 = 0;
        for (results, 0..) |result, turn| {
            const line = 1 + 3 * turn;
            for (0..5) |piece| {
                @memset(plot.cells[line][piece * 8 ..][0..7], if (piece == turn) '#' else '.');
            }
            mean += result / 5;
            _ = std.fmt.bufPrint(plot.cells[line][42..], "{d:.1}%", .{100 * result}) catch unreachable;
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "turn {d}: '#' is asked, '.' is learned from", .{turn + 1}) catch unreachable);
            try pause(io, out, 900);
        }
        var name: [80]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "all rows were asked once, and the mean is {d:.1}%", .{100 * mean}) catch unreachable);
        try pause(io, out, 2000);
    }
}
// #endregion turns-mode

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
    _ = @import("split.zig");
    _ = @import("taylor.zig");
    _ = @import("words.zig");
}
