//! ai: artificial intelligence from the ground up. Step 16: trees that ask questions, and forests that vote.
//! `zig build run` prints numbers. `zig build run -- edge`, `grow` and `forest` move until you press Ctrl+C.

const std = @import("std");
const split = @import("split.zig");
const tree = @import("tree.zig");
const Row = split.Row;
const Tree = tree.Tree;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, edge, grow, forest };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("edge, grow or forest\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .edge => try edge(init.io, random, out),
        .grow => try grow(init.io, random, out),
        .forest => try forest(init.io, random, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    var prng: std.Random.DefaultPrng = .init(16);
    const random = prng.random();
    var rows: [2300]Row = undefined;
    split.moons(random, &rows);
    var order: [2300]usize = undefined;
    _ = split.split(random, &order);
    const known = order[0..300];
    const others = order[300..];

    // #region depth
    try out.writeAll("questions   leaves   on what it learned   on others\n");
    for ([_]usize{ 1, 2, 3, 4, 5, 7, 10, 100 }) |depth| {
        var one: [1]Tree = .{.{}};
        _ = one[0].grow(&rows, known, depth, null);
        try out.print("{d:>9} {d:>8} {d:>19.1}% {d:>10.1}%\n", .{ depth, one[0].leaves(), 100 * tree.right(&one, &rows, known), 100 * tree.right(&one, &rows, others) });
    }
    // #endregion depth

    // #region forest
    var trees: [200]Tree = undefined;
    tree.forest(random, &rows, known, &trees);
    var mean: f64 = 0;
    for (0..trees.len) |t| mean += tree.right(trees[t..][0..1], &rows, others) / trees.len;
    try out.print("\none tree of the forest, on average: {d:.1}%\n", .{100 * mean});
    try out.writeAll("trees   on others\n");
    for ([_]usize{ 1, 3, 10, 30, 100, 200 }) |count| {
        try out.print("{d:>5} {d:>10.1}%\n", .{ count, 100 * tree.right(trees[0..count], &rows, others) });
    }
    try out.writeAll("\n");
    // #endregion forest

    // #region units
    // The first input 1000 times as large, as if somebody wrote millimetres instead of metres. The same draws of rows as before.
    var small = rows;
    for (&small) |*row| row.x[0] *= 1000;
    for ([_][]const Row{ &rows, &small }, [_][]const u8{ "as they are", "one input x 1000" }) |table, name| {
        var again: std.Random.DefaultPrng = .init(17);
        tree.forest(again.random(), table, known, &trees);
        try out.print("{s:>17}: forest {d:.1}%, 15 neighbours {d:.1}%\n", .{
            name, 100 * tree.right(&trees, table, others), 100 * split.right(table, known, 15, others),
        });
    }
    // #endregion units
}

const window: Plot = .init(.{ .left = -2.4, .right = 2.4, .low = -1.6, .high = 1.6 });

/// '.' where the trees say yes, and all rows on top.
fn map(trees: []const Tree, rows: []const Row) Plot {
    var plot = window;
    for (&plot.cells, 0..) |*cells, l| for (cells, 0..) |*cell, c| {
        const place = [_]f64{ @as(f64, @floatFromInt(c)) / 10 - 2.4, 1.6 - @as(f64, @floatFromInt(l)) / 5 };
        cell.* = if (tree.vote(trees, place) > 0.5) '.' else ' ';
    };
    for (rows) |row| plot.dot(row.x[0], row.x[1], if (row.yes) 'Y' else 'n');
    return plot;
}

// #region edge
/// One question: the edge moves to the right, and a bar shows how mixed both groups are. Then it goes to the best place.
fn edge(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var rows: [60]Row = undefined;
        split.moons(random, &rows);
        var chosen: [60]usize = undefined;
        for (&chosen, 0..) |*i, k| i.* = k;
        const answer = tree.best(&rows, &chosen, 0).?;
        for (0..50) |i| {
            const at = if (i == 49) answer.edge else @as(f64, @floatFromInt(i)) / 10 - 2.4;
            var counts: [2][2]usize = @splat(@splat(0)); // below and above, no and yes
            for (rows) |row| counts[@intFromBool(row.x[0] >= at)][@intFromBool(row.yes)] += 1;
            var left: f64 = 0;
            for (counts) |group| left += @as(f64, @floatFromInt(group[0] + group[1])) / 60 * tree.mixed(group[1], group[0] + group[1]);
            var plot = window;
            for (0..17) |l| plot.dot(at, 1.6 - @as(f64, @floatFromInt(l)) / 5, '#');
            for (rows) |row| plot.dot(row.x[0], row.x[1], if (row.yes) 'Y' else 'n');
            const bar: [30]u8 = @splat('=');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{s} {d:>5.2}: still mixed {d:.3} {s}", .{
                if (i == 49) "the best edge," else "is it below", at, left, bar[0..@intFromFloat(60 * left)],
            }) catch unreachable);
            try pause(io, out, if (i == 49) 2500 else 90);
        }
    }
}
// #endregion edge

// #region grow
/// A tree that may ask one more question each time, until every row it knows is right.
fn grow(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var rows: [120]Row = undefined;
        split.moons(random, &rows);
        var chosen: [120]usize = undefined;
        for (&chosen, 0..) |*i, k| i.* = k;
        for (0..12) |depth| {
            var one: [1]Tree = .{.{}};
            _ = one[0].grow(&rows, &chosen, depth, null);
            var name: [80]u8 = undefined;
            try show(out, map(&one, &rows), std.fmt.bufPrint(&name, "{d} questions deep, {d} leaves: {d:.0}% right on what it knows", .{ depth, one[0].leaves(), 100 * tree.right(&one, &rows, &chosen) }) catch unreachable);
            try pause(io, out, 900);
        }
        try pause(io, out, 1200);
    }
}
// #endregion grow

// #region forest-mode
/// One tree after the other joins in, and the border calms down.
fn forest(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var rows: [120]Row = undefined;
        split.moons(random, &rows);
        var chosen: [120]usize = undefined;
        for (&chosen, 0..) |*i, k| i.* = k;
        var trees: [60]Tree = undefined;
        tree.forest(random, &rows, &chosen, &trees);
        for (1..61) |count| {
            var name: [80]u8 = undefined;
            try show(out, map(trees[0..count], &rows), std.fmt.bufPrint(&name, "{d} trees vote", .{count}) catch unreachable);
            try pause(io, out, if (count < 6) 700 else 120);
        }
        try pause(io, out, 1800);
    }
}
// #endregion forest-mode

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
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
