//! ai: artificial intelligence from the ground up. Step 21: a road past each layer.
//! `zig build run` prints numbers. `zig build run -- fade`, `stack` and `spiral` move until you press Ctrl+C.

const std = @import("std");
const deeps = @import("deep.zig");
const graphs = @import("graph.zig");
const Deep = deeps.Deep;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Optimizer = @import("optimizer.zig").Optimizer;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, fade, stack, spiral };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("fade, stack or spiral\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .fade => try fade(init.io, random, out),
        .stack => try stack(init.io, random, out),
        .spiral => try spiral(init.io, random, out),
    }
}

/// One step with Adam, and the loss from before.
fn learn(scratch: *std.heap.ArenaAllocator, net: Deep, optimizer: *Optimizer, inputs: Grid, answers: []const usize) !f64 {
    defer _ = scratch.reset(.retain_capacity);
    var graph: Graph = .{ .arena = scratch.allocator() };
    const loss = try graph.cost(try net.forward(&graph, inputs, &.{}), answers);
    graph.backward(loss);
    optimizer.step(net.params);
    return graph.at(loss).values[0];
}

fn all(out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(21);
    const random = prng.random();
    const inputs: Grid = try .init(arena.allocator(), 100, 2);
    var answers: [100]usize = undefined;
    deeps.spirals(random, inputs, &answers);

    // #region slopes
    try out.writeAll("how large the slopes are, before the first step\nlayers     at the last   in the middle   at the first\n");
    for ([_]usize{ 5, 20, 50 }) |layers| for ([_]bool{ false, true }) |road| {
        defer _ = scratch.reset(.retain_capacity);
        const net: Deep = try .init(scratch.allocator(), random, 2, 16, layers, 2, road);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const seen = try scratch.allocator().alloc(graphs.Id, layers);
        graph.backward(try graph.cost(try net.forward(&graph, inputs, seen), &answers));
        try out.print("{d:>3} {s}{e:>10.1} {e:>15.1} {e:>14.1}\n", .{
            layers,
            if (road) "road " else "plain",
            deeps.size(graph.at(seen[layers - 1])),
            deeps.size(graph.at(seen[layers / 2])),
            deeps.size(graph.at(seen[0])),
        });
    };
    // #endregion slopes

    // #region depths
    try out.writeAll("\nloss after 300 steps\nlayers    plain     road\n");
    for ([_]usize{ 1, 5, 10, 20, 40 }) |layers| {
        try out.print("{d:>6}", .{layers});
        for ([_]bool{ false, true }) |road| {
            var same: std.Random.DefaultPrng = .init(5);
            const net: Deep = try .init(arena.allocator(), same.random(), 2, 16, layers, 2, road);
            var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.003, net.params);
            var loss: f64 = 0;
            for (0..300) |_| loss = try learn(&scratch, net, &optimizer, inputs, &answers);
            try out.print("{d:>9.3}", .{loss});
        }
        try out.writeAll("\n");
    }
    // #endregion depths
}

/// How long the bar for a slope is, by its logarithm: 7 characters less are ten times smaller.
fn wide(slope: f64) usize {
    return @intFromFloat(std.math.clamp(42 + 7 * std.math.log10(@max(slope, 1e-9)), 0, 48));
}

// #region fade
/// The slopes on their way back through 16 layers, the last one at the top. First plain, then with the road.
fn fade(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) for ([_]bool{ false, true }) |road| {
        defer _ = arena.reset(.retain_capacity);
        const inputs: Grid = try .init(arena.allocator(), 60, 2);
        var answers: [60]usize = undefined;
        deeps.spirals(random, inputs, &answers);
        const net: Deep = try .init(arena.allocator(), random, 2, 8, 48, 2, road);
        var graph: Graph = .{ .arena = arena.allocator() };
        var seen: [48]graphs.Id = undefined;
        graph.backward(try graph.cost(try net.forward(&graph, inputs, &seen), &answers));
        var plot: Plot = .{};
        for (0..16) |line| {
            const layer = 47 - 3 * line;
            const slope = deeps.size(graph.at(seen[layer]));
            for (plot.cells[line][0..wide(slope)]) |*cell| cell.* = '#';
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{s}, back at layer {d} of 48: {e:.1}", .{ if (road) "with the road" else "plain", layer + 1, slope }) catch unreachable);
            try pause(io, out, 200);
        }
        try pause(io, out, 1800);
    };
}
// #endregion fade

// #region stack
/// What comes out of more and more layers, for inputs from the left to the right. '*' is plain, 'o' has the road.
fn stack(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) {
        var plain: [49]f64 = undefined;
        for (&plain, 0..) |*x, i| x.* = (@as(f64, @floatFromInt(i)) - 24) / 6;
        var road = plain;
        for (0..30) |layer| {
            var plot: Plot = .init(.{});
            for (plain, road, 0..) |a, b, i| {
                plot.dot((@as(f64, @floatFromInt(i)) - 24) / 6, b, 'o');
                plot.dot((@as(f64, @floatFromInt(i)) - 24) / 6, a, '*');
            }
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "{d} layers: plain from {d:.3} to {d:.3}", .{ layer, std.mem.min(f64, &plain), std.mem.max(f64, &plain) }) catch unreachable);
            const w = random.floatNorm(f64);
            const b = 0.5 * random.floatNorm(f64);
            for (&plain, &road) |*x, *y| {
                x.* = std.math.tanh(w * x.* + b);
                y.* += 0.2 * std.math.tanh(w * y.* + b);
            }
            try pause(io, out, 300);
        }
        try pause(io, out, 1200);
    }
}
// #endregion stack

// #region spiral
/// Two networks with 20 layers learn the same two spirals: plain on the left, with the road on the right.
fn spiral(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        defer _ = arena.reset(.retain_capacity);
        const inputs: Grid = try .init(arena.allocator(), 60, 2);
        var answers: [60]usize = undefined;
        deeps.spirals(random, inputs, &answers);
        const places: Grid = try .init(arena.allocator(), 17 * 24, 2);
        for (0..places.rows) |i| {
            places.values[2 * i] = (@as(f64, @floatFromInt(i % 24)) - 11.5) / 5;
            places.values[2 * i + 1] = (8 - @as(f64, @floatFromInt(i / 24))) / 3.6;
        }
        var nets: [2]Deep = undefined;
        var walkers: [2]Optimizer = undefined;
        for (&nets, &walkers, [_]bool{ false, true }) |*net, *walker, road| {
            net.* = try .init(arena.allocator(), random, 2, 12, 20, 2, road);
            walker.* = try .init(arena.allocator(), .adam, 0.004, net.params);
        }
        for (0..60) |turn| {
            var plot: Plot = .{};
            var losses: [2]f64 = undefined;
            for (nets, &walkers, &losses, 0..) |net, *walker, *loss, side| {
                for (0..5) |_| loss.* = try learn(&scratch, net, walker, inputs, &answers);
                defer _ = scratch.reset(.retain_capacity);
                var graph: Graph = .{ .arena = scratch.allocator() };
                const scores = graph.at(try net.forward(&graph, places, &.{})).values;
                for (0..places.rows) |i| plot.cells[i / 24][25 * side + i % 24] = if (scores[2 * i + 1] > scores[2 * i]) '.' else ' ';
                for (answers, 0..) |answer, i| {
                    const x = @round(5 * inputs.values[2 * i] + 11.5);
                    const y = @round(8 - 3.6 * inputs.values[2 * i + 1]);
                    if (x < 0 or x > 23 or y < 0 or y > 16) continue;
                    plot.cells[@intFromFloat(y)][25 * side + @as(usize, @intFromFloat(x))] = if (answer == 1) 'O' else 'i';
                }
            }
            for (&plot.cells) |*cells| cells[24] = '|';
            var name: [80]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: loss {d:.3} plain, {d:.3} with the road", .{ 5 * turn + 5, losses[0], losses[1] }) catch unreachable);
            try pause(io, out, 40);
        }
        try pause(io, out, 2000);
    }
}
// #endregion spiral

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
    _ = @import("deep.zig");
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
