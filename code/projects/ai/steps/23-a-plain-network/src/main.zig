//! ai: artificial intelligence from the ground up. Step 23: a plain network that reads digits.
//! `zig build run` prints numbers. `zig build run -- train`, `guess` and `looks` move until you press Ctrl+C.

const std = @import("std");
const digits = @import("digits.zig");
const training = @import("training.zig");
const Network = @import("network.zig").Network;
const Optimizer = @import("optimizer.zig").Optimizer;
const Pictures = digits.Pictures;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, train, guess, looks };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("train, guess or looks\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    const done = switch (mode) {
        .all => all(init.io, out),
        .train => train(init.io, random, out),
        .guess => guess(init.io, random, out),
        .looks => looks(init.io, random, out),
    };
    done catch |err| switch (err) {
        error.FileNotFound => try out.writeAll(digits.help),
        else => return err,
    };
}

fn all(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(23);
    const random = prng.random();
    const learn = try digits.load(io, arena.allocator(), .learn);
    const others = try digits.load(io, arena.allocator(), .judge);
    const order = try training.inOrder(arena.allocator(), learn.answers.len);

    // #region sizes
    // Without a hidden layer, with a small one, and with a larger one.
    for ([_][]const usize{ &.{ 784, 10 }, &.{ 784, 32, 10 }, &.{ 784, 128, 10 } }) |sizes| {
        const net: Network = try .init(arena.allocator(), random, sizes);
        var weights: usize = 0;
        for (net.params) |param| weights += param.values.len;
        try out.print("{any}: {d} weights\n round     loss   what it learned   others\n", .{ sizes, weights });
        var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.002, net.params);
        for (1..6) |number| {
            const loss = try training.round(&scratch, net, &optimizer, learn, order, 64, random);
            const known = try training.judge(&scratch, net, learn, 10_000);
            const fresh = try training.judge(&scratch, net, others, 10_000);
            try out.print("{d:>6} {d:>8.4} {d:>16.2}% {d:>7.2}%\n", .{ number, loss, 100 * known, 100 * fresh });
            try out.flush();
        }
        const name = try std.fmt.allocPrint(arena.allocator(), "plain-{d}.net", .{weights});
        try training.save(io, arena.allocator(), name, net.params);
        try out.print("kept in {s}\n\n", .{name});
    }
    // #endregion sizes
}

/// Digits side by side, and below each one what the network says.
fn say(scratch: *std.heap.ArenaAllocator, out: *std.Io.Writer, net: Network, pictures: Pictures, which: []const usize) !void {
    var some: [4][]const u8 = undefined;
    for (which, some[0..which.len]) |i, *one| one.* = pictures.one(i);
    try digits.draw(out, 28, some[0..which.len]);
    for (which) |i| {
        const chances = try training.chances(scratch, net, pictures.one(i));
        const best = std.mem.findMax(f64, &chances);
        try out.print("{s} {d}, sure by {d:>3.0}%            ", .{ if (best == pictures.answers[i]) "    yes:" else "NO, not:", best, 100 * chances[best] });
    }
    try out.writeAll("\x1b[K\n");
}

// #region train
/// A network learns, and after every few batches it says what it sees in the same three pictures.
fn train(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const learn = try digits.load(io, arena.allocator(), .learn);
    const others = try digits.load(io, arena.allocator(), .judge);
    const order = try training.inOrder(arena.allocator(), learn.answers.len);
    while (true) {
        const net: Network = try .init(arena.allocator(), random, &.{ 784, 32, 10 });
        var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.002, net.params);
        random.shuffle(usize, order);
        const which = [_]usize{ random.uintLessThan(usize, 10_000), random.uintLessThan(usize, 10_000), random.uintLessThan(usize, 10_000) };
        for (0..150) |turn| {
            const right = try training.judge(&scratch, net, others, 500);
            try out.print("\x1b[Hafter {d} pictures: {d:.1}% of 500 others are right\x1b[K\n", .{ 320 * turn, 100 * right });
            const wide: usize = @intFromFloat(80 * right);
            for (0..80) |c| try out.writeByte(if (c < wide) '=' else if (c == 66) '|' else ' '); // the averages of the last step got to 82%
            try out.writeAll("\x1b[K\n");
            try say(&scratch, out, net, others, &which);
            try pause(io, out, 60);
            _ = try training.round(&scratch, net, &optimizer, learn, order[320 * turn ..][0..320], 32, random);
        }
        try pause(io, out, 2000);
    }
}
// #endregion train

// #region guess
/// The trained network and one picture after another, with its probability for each digit.
fn guess(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const others = try digits.load(io, arena.allocator(), .judge);
    const net: Network = try .init(arena.allocator(), random, &.{ 784, 128, 10 });
    training.load(io, arena.allocator(), "plain-101770.net", net.params) catch |err| switch (err) {
        error.FileNotFound => return out.writeAll("Train it first: zig build run -Doptimize=ReleaseFast\n"),
        else => return err,
    };
    var seen: usize = 0;
    while (true) {
        const i = random.uintLessThan(usize, others.answers.len);
        const chances = try training.chances(&scratch, net, others.one(i));
        const wrong = std.mem.findMax(f64, &chances) != others.answers[i];
        seen += 1;
        if (!wrong and seen % 5 != 0) continue; // all mistakes, but only some of the others
        try out.print("\x1b[H{s} It's a {d}.\x1b[K\n", .{ if (wrong) "WRONG!" else "Right.", others.answers[i] });
        try digits.draw(out, 28, &.{others.one(i)});
        for (chances, 0..) |chance, digit| {
            const bar: [50]u8 = @splat('=');
            try out.print("{d} {s} {d:.1}%\x1b[K\n", .{ digit, bar[0..@intFromFloat(50 * chance)], 100 * chance });
        }
        try pause(io, out, if (wrong) 3000 else 1000);
    }
}
// #endregion guess

// #region looks
/// A network without a hidden layer has one weight for each pixel and digit. So its weights are pictures too: here's what
/// speaks for a digit, while the network learns.
fn looks(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const learn = try digits.load(io, arena.allocator(), .learn);
    const order = try training.inOrder(arena.allocator(), learn.answers.len);
    while (true) for ([_][3]usize{ .{ 0, 1, 2 }, .{ 3, 5, 7 }, .{ 4, 8, 9 } }) |three| {
        const net: Network = try .init(arena.allocator(), random, &.{ 784, 10 });
        for (net.params[0].values) |*w| w.* = 0; // so that you only see what it learned
        var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.002, net.params);
        random.shuffle(usize, order);
        for (0..60) |turn| {
            var pictures: [3][784]u8 = undefined;
            for (&pictures, three) |*picture, digit| {
                for (picture, 0..) |*pixel, place| {
                    pixel.* = @intFromFloat(std.math.clamp(600 * net.params[0].values[10 * place + digit], 0, 255));
                }
            }
            try out.print("\x1b[Hafter {d} pictures, this speaks for {d}, {d} and {d}:\x1b[K\n", .{ 640 * turn, three[0], three[1], three[2] });
            try digits.draw(out, 28, &.{ &pictures[0], &pictures[1], &pictures[2] });
            try pause(io, out, 60);
            _ = try training.round(&scratch, net, &optimizer, learn, order[640 * turn ..][0..640], 32, random);
        }
        try pause(io, out, 2000);
    };
}
// #endregion looks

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
    _ = @import("digits.zig");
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
    _ = @import("training.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
