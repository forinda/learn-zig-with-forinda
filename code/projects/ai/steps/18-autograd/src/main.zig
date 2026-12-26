//! ai: artificial intelligence from the ground up. Step 18: a graph that finds its own slopes.
//! `zig build run` prints numbers. `zig build run -- back` and `ring` move until you press Ctrl+C.

const std = @import("std");
const graphs = @import("graph.zig");
const networks = @import("network.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Network = networks.Network;
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, back, ring };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("back or ring\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .back => try back(init.io, random, out),
        .ring => try ring(init.io, random, out),
    }
}

fn all(out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    // #region neuron
    // The neuron from Backpropagation, but nobody works out a slope for it.
    var graph: Graph = .{ .arena = arena.allocator() };
    const x = try graph.number(2);
    const w = try graph.number(0.5);
    const b = try graph.number(-0.4);
    const product = try graph.times(w, x);
    const z = try graph.add(product, b);
    const a = try graph.tanh(z);
    const off = try graph.add(a, try graph.number(-1));
    const loss = try graph.times(off, off);
    graph.backward(loss);
    try out.writeAll("result     value    slope\n");
    inline for (.{ "x", "w", "b", "w x", "z", "a", "a - 1", "loss" }, .{ x, w, b, product, z, a, off, loss }) |name, id| {
        try out.print("{s:<7} {d:>8.3} {d:>8.3}\n", .{ name, graph.at(id).values[0], graph.at(id).slopes[0] });
    }
    // #endregion neuron

    // #region rings
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(18);
    const inputs: Grid = try .init(arena.allocator(), 200, 2);
    var answers: [200]usize = undefined;
    networks.rings(prng.random(), inputs, &answers);
    const network: Network = try .init(arena.allocator(), prng.random(), &.{ 2, 8, 8, 2 });
    var weights: usize = 0;
    for (network.params) |param| weights += param.values.len;
    try out.print("\na network with 2, 8, 8 and 2: {d} weights and biases\nsteps    loss\n", .{weights});
    for (0..301) |i| {
        const now = try network.learn(&scratch, inputs, &answers, 0.5);
        if (i % 50 == 0) try out.print("{d:>5} {d:>7.4}\n", .{ i, now });
    }
    // #endregion rings
}

// #region back
/// The neuron as a chain of results. First the values appear from left to right, then the slopes from right to left.
fn back(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        defer _ = arena.reset(.retain_capacity);
        var graph: Graph = .{ .arena = arena.allocator() };
        const w = try graph.number(2 * random.float(f64) - 1);
        const x = try graph.number(2 * random.float(f64));
        const b = try graph.number(random.float(f64) - 0.5);
        const wx = try graph.times(w, x);
        const z = try graph.add(wx, b);
        const a = try graph.tanh(z);
        const loss = try graph.times(a, a);
        graph.backward(loss);

        const ids = [_]graphs.Id{ w, x, b, wx, z, a, loss };
        const names = [_][]const u8{ "w", "x", "b", "w x", "+ b", "tanh", "squared" };
        const places = [_][2]usize{ .{ 1, 0 }, .{ 7, 0 }, .{ 13, 10 }, .{ 4, 10 }, .{ 7, 20 }, .{ 7, 30 }, .{ 7, 40 } };
        var plot: Plot = .{};
        for (0..2 * ids.len) |turn| {
            const i = if (turn < ids.len) turn else 2 * ids.len - 1 - turn;
            const line, const column = places[i];
            const grid = graph.at(ids[i]);
            if (turn < ids.len) {
                _ = std.fmt.bufPrint(plot.cells[line][column..], "{s}", .{names[i]}) catch unreachable;
                _ = std.fmt.bufPrint(plot.cells[line + 1][column..], "{d:.2}", .{grid.values[0]}) catch unreachable;
            } else {
                _ = std.fmt.bufPrint(plot.cells[line + 2][column..], "{d:.2} <", .{grid.slopes[0]}) catch unreachable;
            }
            try show(out, plot, if (turn < ids.len) "forward: every result is written down" else "backward: each slope goes on to where it came from");
            try pause(io, out, 600);
        }
        try pause(io, out, 2000);
    }
}
// #endregion back

// #region ring
/// A network learns a ring. '.' is where it says "outside".
fn ring(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        defer _ = arena.reset(.retain_capacity);
        const inputs: Grid = try .init(arena.allocator(), 80, 2);
        var answers: [80]usize = undefined;
        networks.rings(random, inputs, &answers);
        const network: Network = try .init(arena.allocator(), random, &.{ 2, 8, 8, 2 });
        const window: Plot = .init(.{ .left = -2.4, .right = 2.4, .low = -2.4, .high = 2.4 });
        const places: Grid = try .init(arena.allocator(), 17 * 49, 2);
        for (0..places.rows) |i| {
            places.values[2 * i] = @as(f64, @floatFromInt(i % 49)) / 10 - 2.4;
            places.values[2 * i + 1] = 2.4 - @as(f64, @floatFromInt(i / 49)) * 0.3;
        }
        for (0..100) |turn| {
            var loss: f64 = 0;
            for (0..2) |_| loss = try network.learn(&scratch, inputs, &answers, 0.5);
            var plot = window;
            for (try network.chances(scratch.allocator(), places), 0..) |chance, i| {
                plot.cells[i / 49][i % 49] = if (chance > 0.5) '.' else ' ';
            }
            _ = scratch.reset(.retain_capacity);
            for (answers, 0..) |answer, i| plot.dot(inputs.values[2 * i], inputs.values[2 * i + 1], if (answer == 1) 'O' else 'i');
            var name: [60]u8 = undefined;
            try show(out, plot, std.fmt.bufPrint(&name, "step {d}: loss {d:.4}", .{ 2 * turn + 2, loss }) catch unreachable);
            try pause(io, out, 70);
        }
        try pause(io, out, 1500);
    }
}
// #endregion ring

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
    _ = @import("plot.zig");
    _ = @import("rare.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("split.zig");
    _ = @import("taylor.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
