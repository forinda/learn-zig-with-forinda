//! ai: artificial intelligence from the ground up. Step 20: neurons that are switched off, and layers in range.
//! `zig build run` prints numbers. `zig build run -- drop`, `layers` and `level` move until you press Ctrl+C.

const std = @import("std");
const graphs = @import("graph.zig");
const networks = @import("network.zig");
const split = @import("split.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Optimizer = @import("optimizer.zig").Optimizer;
const Steady = @import("steady.zig").Steady;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, drop, layers, level };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("drop, layers or level\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .drop => try drop(init.io, random, out),
        .layers => try layers(init.io, random, out),
        .level => try level(init.io, out),
    }
}

const Table = struct { inputs: Grid, answers: []usize };

/// Two half moons, as in Train, validate, test.
fn moons(arena: std.mem.Allocator, random: std.Random, count: usize) !Table {
    const rows = try arena.alloc(split.Row, count);
    split.moons(random, rows);
    const table: Table = .{ .inputs = try .init(arena, count, 2), .answers = try arena.alloc(usize, count) };
    for (rows, table.answers, 0..) |row, *answer, i| {
        answer.* = @intFromBool(row.yes);
        table.inputs.values[2 * i ..][0..2].* = row.x;
    }
    return table;
}

/// One step with Adam, and the loss from before.
fn learn(scratch: *std.heap.ArenaAllocator, steady: Steady, optimizer: *Optimizer, table: Table, random: std.Random) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const loss = try graph.cost(try steady.forward(&graph, table.inputs, random, &.{}), table.answers);
    graph.backward(loss);
    optimizer.step(steady.params);
    return graph.at(loss).values[0];
}

const Result = struct { loss: f64, right: f64 };

/// With all neurons there.
fn judge(scratch: *std.heap.ArenaAllocator, steady: Steady, table: Table) !Result {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const scores = try steady.forward(&graph, table.inputs, null, &.{});
    var right: f64 = 0;
    for (table.answers, 0..) |answer, r| {
        const row = graph.at(scores).values[2 * r ..][0..2];
        if (@intFromBool(row[1] > row[0]) == answer) right += 1 / @as(f64, @floatFromInt(table.answers.len));
    }
    return .{ .loss = graph.at(try graph.cost(scores, table.answers)).values[0], .right = right };
}

fn all(out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(20);
    const random = prng.random();

    // #region drop
    const few = try moons(arena.allocator(), random, 60);
    const others = try moons(arena.allocator(), random, 1000);
    try out.writeAll("60 rows, 2 layers of 32 neurons, 500 steps\n  off   loss on what it learned   loss on others   right on others\n");
    for ([_]f64{ 0, 0.2, 0.5, 0.8 }) |off| {
        var steady: Steady = try .init(arena.allocator(), random, &.{ 2, 32, 32, 2 }, false, 1);
        steady.off = off;
        var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.02, steady.params);
        for (0..500) |_| _ = try learn(&scratch, steady, &optimizer, few, random);
        const known = try judge(&scratch, steady, few);
        const fresh = try judge(&scratch, steady, others);
        try out.print("{d:>4.0}% {d:>25.3} {d:>16.3} {d:>16.1}%\n", .{ 100 * off, known.loss, fresh.loss, 100 * fresh.right });
    }
    // #endregion drop

    // #region spread
    try out.writeAll("\nstandard deviation in each of 10 layers\n");
    for ([_]bool{ false, true }) |steadied| for ([_]f64{ 0.5, 1, 3 }) |scale| {
        const steady: Steady = try .init(arena.allocator(), random, &(.{2} ++ @as([10]usize, @splat(32)) ++ .{2}), steadied, scale);
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        var seen: [10]graphs.Id = undefined;
        _ = try steady.forward(&graph, others.inputs, null, &seen);
        try out.print("{s} x {d:<3}", .{ if (steadied) "level" else "plain", scale });
        for (seen) |id| {
            var square: f64 = 0;
            for (graph.at(id).values) |v| square += v * v / @as(f64, @floatFromInt(graph.at(id).values.len));
            try out.print("{d:>6.3}", .{@sqrt(square)});
        }
        try out.writeAll("\n");
    };
    // #endregion spread

    // #region learn
    try out.writeAll("\nloss after 200 steps, 10 layers of 16 neurons\nweights x     plain     level\n");
    for ([_]f64{ 0.1, 0.3, 1, 3, 10 }) |scale| {
        try out.print("{d:>9}", .{scale});
        for ([_]bool{ false, true }) |steadied| {
            var same: std.Random.DefaultPrng = .init(6);
            const steady: Steady = try .init(arena.allocator(), same.random(), &(.{2} ++ @as([10]usize, @splat(16)) ++ .{2}), steadied, scale);
            var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.003, steady.params);
            const some = try moons(arena.allocator(), same.random(), 100);
            var loss: f64 = 0;
            for (0..200) |_| loss = try learn(&scratch, steady, &optimizer, some, random);
            try out.print("{d:>10.3}", .{loss});
        }
        try out.writeAll("\n");
    }
    // #endregion learn
}

// #region drop-mode
/// Two layers of neurons. Each time, others are off ('.'), and the sum of the rest goes on at about the same height.
fn drop(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var values: [2][16]f64 = undefined;
    for (&values) |*layer| for (layer) |*v| {
        v.* = random.float(f64);
    };
    while (true) for ([_]f64{ 0.2, 0.5, 0.8 }) |off| for (0..30) |turn| {
        var plot: Plot = .{};
        var sums: [2]f64 = @splat(0);
        var whole: f64 = 0;
        for (values, 0..) |layer, l| for (layer, 0..) |v, i| {
            const there = random.float(f64) >= off;
            plot.cells[2 + 5 * l][1 + 3 * i] = if (there) 'O' else '.';
            if (there) sums[l] += v / (1 - off);
            whole += v / 2;
        };
        for (sums, 0..) |sum, l| {
            for (plot.cells[4 + 5 * l][0..@min(49, @as(usize, @intFromFloat(2 * sum)))]) |*cell| cell.* = '=';
        }
        plot.cells[13][@intFromFloat(2 * whole)] = '^';
        _ = std.fmt.bufPrint(plot.cells[14][0..], "the average of both sums, with all neurons there", .{}) catch unreachable;
        var name: [80]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "learning, step {d}: {d:.0}% are off", .{ turn + 1, 100 * off }) catch unreachable);
        try pause(io, out, 250);
    };
}
// #endregion drop-mode

// #region layers
/// How the numbers of a layer are spread, from the first layer to the last. First plain, then levelled.
fn layers(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) for ([_]f64{ 0.5, 3 }) |scale| for ([_]bool{ false, true }) |steadied| {
        defer _ = arena.reset(.retain_capacity);
        const steady: Steady = try .init(arena.allocator(), random, &(.{2} ++ @as([12]usize, @splat(24)) ++ .{2}), steadied, scale);
        const some = try moons(arena.allocator(), random, 60);
        var graph: Graph = .{ .arena = arena.allocator() };
        var seen: [12]graphs.Id = undefined;
        _ = try steady.forward(&graph, some.inputs, null, &seen);
        for (seen, 1..) |id, number| {
            var heaps: [49]f64 = @splat(0);
            for (graph.at(id).values) |v| heaps[@intFromFloat(24.5 + 24 * v)] += 1;
            var plot: Plot = .init(.{ .left = -1, .right = 1, .low = 0, .high = 1 });
            const most = std.mem.max(f64, &heaps);
            for (heaps, 0..) |heap, c| for (0..@intFromFloat(@round(16 * @sqrt(heap / most)))) |up| {
                plot.cells[15 - up][c] = '#';
            };
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "weights x {d}, {s}: layer {d} of 12, from -1 to 1", .{ scale, if (steadied) "levelled" else "plain", number }) catch unreachable);
            try pause(io, out, 350);
        }
        try pause(io, out, 1000);
    };
}
// #endregion layers

// #region level-mode
/// A row of numbers gets moved and stretched. Then every number is levelled, and nothing of that is left.
fn level(io: std.Io, out: *std.Io.Writer) !void {
    const row = [_]f64{ -0.6, -0.2, 0.1, 0.3, 0.9, -0.5 };
    var time: f64 = 0;
    while (true) : (time += 0.06) {
        const move = 1.6 * @sin(time);
        const stretch = 1.4 + @sin(1.7 * time);
        var graphs_arena: [4096]u8 = undefined;
        var fixed: std.heap.FixedBufferAllocator = .init(&graphs_arena);
        var graph: Graph = .{ .arena = fixed.allocator() };
        const grid: Grid = try .init(fixed.allocator(), 1, row.len);
        for (grid.values, row) |*v, x| v.* = move + stretch * x;
        const levelled = graph.at(try graph.level(try graph.leaf(grid)));
        var plot: Plot = .init(.{});
        for (grid.values, levelled.values, "abcdef") |before, after, letter| {
            plot.dot(before, 2, letter);
            plot.dot(after, -2, letter);
        }
        var name: [80]u8 = undefined;
        try show(out, plot, std.fmt.bufPrint(&name, "above: moved by {d:>5.2}, stretched by {d:.2}. Below: levelled", .{ move, stretch }) catch unreachable);
        try pause(io, out, 70);
    }
}
// #endregion level-mode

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
    _ = @import("graph.zig");
    _ = @import("integral.zig");
    _ = @import("likelihood.zig");
    _ = @import("logistic.zig");
    _ = @import("mail.zig");
    _ = @import("matrix.zig");
    _ = @import("network.zig");
    _ = @import("optimizer.zig");
    _ = @import("plot.zig");
    _ = @import("rare.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("split.zig");
    _ = @import("steady.zig");
    _ = @import("taylor.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
