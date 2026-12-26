//! ai: artificial intelligence from the ground up. Step 19: small batches, momentum and Adam.
//! `zig build run` prints numbers. `zig build run -- batch`, `race` and `average` move until you press Ctrl+C.

const std = @import("std");
const networks = @import("network.zig");
const optimizers = @import("optimizer.zig");
const sample = @import("sample.zig");
const Batches = optimizers.Batches;
const Grid = @import("graph.zig").Grid;
const Network = networks.Network;
const Optimizer = optimizers.Optimizer;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, batch, race, average };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("batch, race or average\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .batch => try batch(init.io, random, out),
        .race => try race(init.io, random, out),
        .average => try average(init.io, random, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(19);
    const random = prng.random();
    const inputs: Grid = try .init(arena.allocator(), 2000, 2);
    const answers = try arena.allocator().alloc(usize, 2000);
    networks.rings(random, inputs, answers);

    // #region spread
    // How far the slope of the first weight is off, if you only ask a few rows.
    const network: Network = try .init(arena.allocator(), random, &.{ 2, 8, 8, 2 });
    const slope = &network.params[0].slopes[0];
    _ = try optimizers.slopes(&scratch, network, inputs, answers);
    const truth = slope.*;
    try out.print("the slope from all 2000 rows: {d:.4}\nrows   off by\n", .{truth});
    for ([_]usize{ 1, 4, 16, 64, 256 }) |size| {
        var batches: Batches = try .init(arena.allocator(), 2000, 2, size);
        var squares: f64 = 0;
        for (0..400) |_| {
            batches.next(random, inputs, answers);
            slope.* = 0;
            _ = try optimizers.slopes(&scratch, network, batches.inputs, batches.answers);
            squares += (slope.* - truth) * (slope.* - truth) / 400;
        }
        try out.print("{d:>4} {d:>8.4}\n", .{ size, @sqrt(squares) });
    }
    // #endregion spread

    // #region rounds
    try out.writeAll("\nfive rounds through 2000 rows, rate 0.2\nrows in a batch   steps    loss\n");
    for ([_]usize{ 2000, 200, 50, 10, 1 }) |size| {
        var same: std.Random.DefaultPrng = .init(5);
        const fresh: Network = try .init(arena.allocator(), same.random(), &.{ 2, 8, 8, 2 });
        var batches: Batches = try .init(arena.allocator(), 2000, 2, size);
        const steps = 5 * 2000 / size;
        for (0..steps) |_| {
            batches.next(same.random(), inputs, answers);
            _ = try fresh.learn(&scratch, batches.inputs, batches.answers, 0.2);
        }
        try out.print("{d:>15} {d:>7} {d:>7.4}\n", .{ size, steps, try optimizers.lossOf(&scratch, fresh, inputs, answers) });
    }
    // #endregion rounds

    // #region rates
    // The second input is 10 times smaller than the first.
    const uneven: Grid = try .init(arena.allocator(), 2000, 2);
    for (uneven.values, inputs.values, 0..) |*new, old, i| new.* = if (i % 2 == 0) old else old / 10;
    for ([_]Grid{ inputs, uneven }, [_][]const u8{ "both inputs alike", "one input 10 times smaller" }) |table, name| {
        try out.print("\n{s}, 400 steps with 50 rows\n    rate   plain   momentum    Adam\n", .{name});
        for ([_]f64{ 0.001, 0.01, 0.1, 1 }) |rate| {
            try out.print("{d:>8}", .{rate});
            inline for (.{ .plain, .momentum, .adam }, .{ 8, 11, 8 }) |kind, wide| {
                var same: std.Random.DefaultPrng = .init(5);
                const fresh: Network = try .init(arena.allocator(), same.random(), &.{ 2, 8, 8, 2 });
                var optimizer: Optimizer = try .init(arena.allocator(), kind, rate, fresh.params);
                var batches: Batches = try .init(arena.allocator(), 2000, 2, 50);
                for (0..400) |_| {
                    batches.next(same.random(), table, answers);
                    _ = try optimizers.slopes(&scratch, fresh, batches.inputs, batches.answers);
                    optimizer.step(fresh.params);
                }
                try out.print("{d:>" ++ std.fmt.comptimePrint("{d}", .{wide}) ++ ".3}", .{try optimizers.lossOf(&scratch, fresh, table, answers)});
            }
            try out.writeAll("\n");
        }
    }
    // #endregion rates
}

/// The slopes of a long, narrow valley: 100 times steeper across than along.
fn valleySlopes(place: [2]f64) [2]f64 {
    return .{ place[0] / 50, 2 * place[1] };
}

const letters = "pmA";

// #region race
/// Three ways down the same valley: p goes straight along the slope, m has momentum, and A is Adam.
fn race(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        defer _ = arena.reset(.retain_capacity);
        const start = [2]f64{ -3.6, 1.5 + 2 * random.float(f64) };
        var grids: [3]Grid = undefined;
        var walkers: [3]Optimizer = undefined;
        for (&grids, &walkers, [_]f64{ 0.8, 0.5, 0.25 }, [_]@FieldType(Optimizer, "kind"){ .plain, .momentum, .adam }) |*grid, *walker, rate, kind| {
            grid.* = try .init(arena.allocator(), 1, 2);
            grid.values[0..2].* = start;
            walker.* = try .init(arena.allocator(), kind, rate, &.{grid.*});
        }
        var trail: Plot = .init(.{});
        for (0..50) |turn| {
            var plot = trail;
            for (grids, letters) |grid, letter| {
                trail.dot(grid.values[0], grid.values[1], letter + @as(u8, if (letter == 'A') 32 else 0));
                plot.dot(grid.values[0], grid.values[1], '#');
            }
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: still {d:.2} (p), {d:.2} (m) and {d:.2} (a) away", .{
                turn, std.math.hypot(grids[0].values[0], grids[0].values[1]), std.math.hypot(grids[1].values[0], grids[1].values[1]), std.math.hypot(grids[2].values[0], grids[2].values[1]),
            }) catch unreachable);
            for (&grids, &walkers) |grid, *walker| {
                grid.slopes[0..2].* = valleySlopes(grid.values[0..2].*);
                walker.step(&.{grid});
            }
            try pause(io, out, 150);
        }
        try pause(io, out, 1500);
    }
}
// #endregion race

// #region batch
/// The slope from all rows is the arrow to '#'. Every '.' is the same slope, but from a small batch.
fn batch(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]usize{ 1, 4, 16, 64 }) |size| {
        var plot: Plot = .init(.{ .left = -4, .right = 6, .low = -4, .high = 6 });
        for (0..120) |_| {
            var sum: [2]f64 = @splat(0);
            for (0..size) |_| for (&sum) |*s| {
                s.* += (1.5 + 2 * sample.normal(random)) / @as(f64, @floatFromInt(size));
            };
            plot.dot(sum[0], sum[1], '.');
            plot.dot(1.5, 1.5, '#');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} rows in a batch: off by about {d:.2}", .{ size, 2 / @sqrt(@as(f64, @floatFromInt(size))) }) catch unreachable);
            try pause(io, out, 25);
        }
        try pause(io, out, 1200);
    };
}
// #endregion batch

// #region average
/// Noisy slopes come in one by one ('.'). '*' is the average that keeps 90% of itself, and '#' is Adam's step.
fn average(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 0.3, 1, 3 }) |size| {
        var plot: Plot = .init(.{ .left = 0, .right = 48 });
        var mean: f64 = 0;
        var square: f64 = 0;
        for (0..49) |i| {
            const x: f64 = @floatFromInt(i);
            // Halfway through, the slope turns around.
            const slope = size * (@as(f64, if (i < 25) 1 else -1) + 0.8 * sample.normal(random));
            mean = 0.9 * mean + 0.1 * slope;
            square = 0.999 * square + 0.001 * slope * slope;
            const step = mean / (1 - std.math.pow(f64, 0.9, x + 1)) / @sqrt(square / (1 - std.math.pow(f64, 0.999, x + 1)));
            plot.dot(x, slope, '.');
            plot.dot(x, mean / (1 - std.math.pow(f64, 0.9, x + 1)), '*');
            plot.dot(x, step, '#');
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "slopes around {d}: mean {d:>5.2}, Adam's step {d:>5.2} x the rate", .{ size, mean, step }) catch unreachable);
            try pause(io, out, 90);
        }
        try pause(io, out, 1200);
    };
}
// #endregion average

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
    _ = @import("taylor.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
