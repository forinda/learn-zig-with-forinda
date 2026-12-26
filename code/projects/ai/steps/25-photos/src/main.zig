//! ai: artificial intelligence from the ground up. Step 25: colour photos, and a deeper network with filters.
//! `zig build run` prints numbers. `zig build run -- colours`, `vary`, `reach` and `learn` move until you press Ctrl+C.

const std = @import("std");
const crews = @import("crew.zig");
const photos = @import("photos.zig");
const sights = @import("sight.zig");
const training = @import("training.zig");
const Crew = crews.Crew;
const Network = @import("network.zig").Network;
const Optimizer = @import("optimizer.zig").Optimizer;
const Sight = sights.Sight;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, colours, vary, reach, learn };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("colours, vary, reach or learn\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    const done = switch (mode) {
        .all => all(init.io, out),
        .colours => colours(init.io, random, out),
        .vary => vary(init.io, random, out),
        .reach => reach(init.io, random, out),
        .learn => learn(init.io, random, out),
    };
    done catch |err| switch (err) {
        error.FileNotFound => try out.writeAll(photos.help),
        else => return err,
    };
}

/// 1, 2, 4 or 8 helpers, as many as the computer has room for. A batch of 64 can be dealt out equally to all of them.
fn helpers() usize {
    const cores = std.Thread.getCpuCount() catch 1;
    return @min(8, std.math.floorPowerOfTwo(usize, @max(1, cores)));
}

// #region study
/// Learns for some rounds with steps that get smaller, and keeps the network in a file.
fn study(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, net: anytype, rounds: usize, rate: f64, varied: bool, name: []const u8, random: std.Random) !void {
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const known = try photos.load(io, arena, .learn);
    const others = try photos.load(io, arena, .judge);
    const order = try training.inOrder(arena, known.answers.len);
    var weights: usize = 0;
    for (net.params) |param| weights += param.values.len;
    try out.print("{s}: {d} weights, {d} helpers\n round     loss   what it learned   others\n", .{ name, weights, helpers() });
    try out.flush();
    var optimizer: Optimizer = try .init(arena, .adam, rate, net.params);
    const crew: Crew = try .init(arena, helpers(), net.params);
    defer crew.deinit();
    for (0..rounds) |number| {
        optimizer.rate = rate * @as(f64, @floatFromInt(rounds - number)) / @as(f64, @floatFromInt(rounds));
        const loss = try crews.round(crew, &scratch, net, &optimizer, known, order, 64, random, if (varied) photos.vary else null);
        // 2,000 are enough to see where it's going. The last time, all 10,000 count.
        const count: usize = if (number + 1 == rounds) 10_000 else 2_000;
        const old = try training.judge(&scratch, net, known, count);
        const fresh = try training.judge(&scratch, net, others, count);
        try out.print("{d:>6} {d:>8.3} {d:>16.1}% {d:>7.1}%\n", .{ number + 1, loss, 100 * old, 100 * fresh });
        try out.flush();
    }
    try training.save(io, arena, name, net.params);
    try out.writeAll("\n");
}
// #endregion study

fn all(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(25);
    const random = prng.random();
    // The best plain network from the digits, only with more inputs.
    const plain: Network = try .init(arena.allocator(), random, &.{ 3072, 128, 10 });
    try study(io, arena.allocator(), out, plain, 5, 0.0005, false, "plain-photos.net", random);
    const sight: Sight = try .init(arena.allocator(), random, 8);
    try study(io, arena.allocator(), out, sight, 10, 0.003, true, "sight.net", random);
}

// #region colours
/// A photo, and what's in it of red, green and blue.
fn colours(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const others = try photos.load(io, arena.allocator(), .judge);
    while (true) {
        const i = random.uintLessThan(usize, others.answers.len);
        // One colour after another gets brighter in the first photo, until all three are there.
        for (0..31) |turn| {
            const photo = others.one(i)[0..3072];
            var some: [3072]u8 = undefined;
            var layers: [3][3072]u8 = @splat(@splat(0));
            for (photo, &some, 0..) |v, *mixed, place| {
                const layer = place / 1024;
                const part = @min(10, turn -| 10 * layer);
                mixed.* = @intCast(@as(usize, v) * part / 10);
                layers[layer][place] = v;
            }
            try out.print("\x1b[H{s}: {s}\x1b[K\n", .{ photos.names[others.answers[i]], if (turn <= 10) "red" else if (turn <= 20) "and green" else "and blue" });
            try photos.draw(out, &.{ &some, &layers[0] });
            try photos.draw(out, &.{ &layers[1], &layers[2] });
            try pause(io, out, if (turn == 30) 2000 else 80);
        }
    }
}
// #endregion colours

// #region vary-mode
/// On the left a photo, on the right what the network gets of it: something else each time.
fn vary(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const known = try photos.load(io, arena.allocator(), .learn);
    while (true) {
        const i = random.uintLessThan(usize, known.answers.len);
        const photo = known.one(i)[0..3072];
        for (0..12) |_| {
            const turn = random.boolean();
            const right = random.intRangeAtMost(isize, -3, 3);
            const down = random.intRangeAtMost(isize, -3, 3);
            const other = photos.varied(u8, photo, turn, right, down);
            try out.print("\x1b[Hstill a {s}: {s}, moved by {d:>2} and {d:>2}\x1b[K\n", .{ photos.names[known.answers[i]], if (turn) "turned over" else "not turned ", right, down });
            try photos.draw(out, &.{ photo, &other });
            try pause(io, out, 500);
        }
    }
}
// #endregion vary-mode

// #region reach-mode
/// How much of a photo a single place in each stage sees. The rest is dark.
fn reach(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const others = try photos.load(io, arena.allocator(), .judge);
    while (true) {
        const photo = others.one(random.uintLessThan(usize, others.answers.len))[0..3072];
        for (0..3) |stage| {
            const side = @as(usize, 16) >> @intCast(stage);
            for (0..side) |row| {
                const column = (row * 5 + side / 2) % side;
                const high = sights.reach(stage, row);
                const wide = sights.reach(stage, column);
                var seen = photo.*;
                for (&seen, 0..) |*v, i| {
                    const inside = i % 1024 / 32 >= high[0] and i % 1024 / 32 <= high[1] and i % 32 >= wide[0] and i % 32 <= wide[1];
                    if (!inside) v.* /= 5;
                }
                try out.print("\x1b[Hstage {d}, row {d} of {d}: it sees {d} x {d} pixels\x1b[K\n", .{ stage + 1, row + 1, side, high[1] - high[0] + 1, wide[1] - wide[0] + 1 });
                try photos.draw(out, &.{ photo, &seen });
                try pause(io, out, 350);
            }
        }
    }
}
// #endregion reach-mode

// #region learn-mode
/// A new network learns, and says after every few batches what it takes three photos for.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const known = try photos.load(io, arena.allocator(), .learn);
    const others = try photos.load(io, arena.allocator(), .judge);
    const order = try training.inOrder(arena.allocator(), known.answers.len);
    random.shuffle(usize, order);
    const net: Sight = try .init(arena.allocator(), random, 8);
    var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.003, net.params);
    const crew: Crew = try .init(arena.allocator(), helpers(), net.params);
    defer crew.deinit();
    var turn: usize = 0;
    while (true) : (turn += 1) {
        const from = 640 * turn % (known.answers.len - 640);
        const right = try training.judge(&scratch, net, others, 200);
        try out.print("\x1b[Hafter {d} photos: {d:.1}% of 200 others are right\x1b[K\n", .{ 640 * turn, 100 * right });
        // Three others for a while, and then the next three.
        const first = 200 + 3 * (turn / 20 % 1000);
        try photos.draw(out, &.{ others.one(first)[0..3072], others.one(first + 1)[0..3072], others.one(first + 2)[0..3072] });
        for (first..first + 3) |i| {
            const chances = try training.chances(&scratch, net, others.one(i));
            const best = std.mem.findMax(f64, &chances);
            try out.print("{s:<5} {s} {s:<5} {d:>3.0}%             ", .{ photos.names[others.answers[i]], if (best == others.answers[i]) "yes," else "NO, ", photos.names[best], 100 * chances[best] });
        }
        try out.writeAll("\x1b[K\n");
        try pause(io, out, 1);
        _ = try crews.round(crew, &scratch, net, &optimizer, known, order[from..][0..640], 64, random, photos.vary);
    }
}
// #endregion learn-mode

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

test {
    _ = @import("agama.zig");
    _ = @import("bayes.zig");
    _ = @import("confidence.zig");
    _ = @import("crew.zig");
    _ = @import("curve.zig");
    _ = @import("deep.zig");
    _ = @import("derivative.zig");
    _ = @import("digits.zig");
    _ = @import("eigen.zig");
    _ = @import("filters.zig");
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
    _ = @import("photos.zig");
    _ = @import("plot.zig");
    _ = @import("rare.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("sight.zig");
    _ = @import("split.zig");
    _ = @import("steady.zig");
    _ = @import("taylor.zig");
    _ = @import("training.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
