//! ai: artificial intelligence from the ground up. Step 31: several attention heads side by side.
//! `zig build run` prints numbers. `zig build run -- look`, `learn` and `write` move until you press Ctrl+C.

const std = @import("std");
const corpus = @import("corpus.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const training = @import("training.zig");
const Guesser = @import("heads.zig").Guesser;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, look, learn, write };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("look, learn or write\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .look => try look(init.io, random, out, try trained(init.io, arena, out)),
        .learn => try learn(init.io, random, out),
        .write => try write(init.io, random, out, try trained(init.io, arena, out)),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region all
/// The averages of eight networks.
const Score = struct {
    count: usize,
    early: f64 = 0,
    late: f64 = 0,
    wrong: usize = 0,

    fn measure(score: *Score) void {
        score.eight() catch |err| std.debug.panic("{t}", .{err});
    }

    fn eight(score: *Score) !void {
        var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer arena.deinit();
        var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer scratch.deinit();
        for (0..8) |seed| {
            var prng: std.Random.DefaultPrng = .init(31 + seed);
            const random = prng.random();
            var net: Guesser = try .init(arena.allocator(), random, score.count);
            for (0..600) |done| {
                _ = try sentences.batch(&scratch, &net, random, 0.01, done, 600);
                if (done == 99) score.early += try sentences.judge(&scratch, &net, random, true, 1000) / 8;
            }
            score.late += try sentences.judge(&scratch, &net, random, true, 1000) / 8;
            score.wrong += 1000 - try sentences.allowed(&scratch, &net, random, 1000);
        }
    }
};

/// Four sizes at the same time, each on a thread of its own.
fn all(out: *std.Io.Writer) !void {
    var scores = [_]Score{ .{ .count = 1 }, .{ .count = 2 }, .{ .count = 4 }, .{ .count = 8 } };
    var threads: [scores.len]std.Thread = undefined;
    for (&threads, &scores) |*thread, *score| thread.* = try .spawn(.{}, Score.measure, .{score});
    for (threads) |thread| thread.join();
    try out.writeAll("heads   loss after 100 batches   after 600   wrong sentences\n");
    for (scores) |score| try out.print("{d:>5} {d:>24.3} {d:>11.3} {d:>9} of 1000\n", .{ score.count, score.early, score.late, score.wrong / 8 });
    try out.print("the best possible: {d:.3}\n", .{corpus.floor()});
}
// #endregion all

/// A network with four heads, from the file, or trained now and kept.
fn trained(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !Guesser {
    var prng: std.Random.DefaultPrng = .init(32);
    var net: Guesser = try .init(arena, prng.random(), 4);
    if (training.load(io, arena, "heads.net", net.params)) return net else |err| if (err != error.FileNotFound) return err;
    try out.writeAll("it learns first, just this once\n");
    try out.flush();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    for (0..600) |done| _ = try sentences.batch(&scratch, &net, prng.random(), 0.01, done, 600);
    try training.save(io, arena, "heads.net", net.params);
    return net;
}

// #region look-mode
/// Reads a sentence, and shows for each word where the four heads look.
fn look(io: std.Io, random: std.Random, out: *std.Io.Writer, net: Guesser) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        const sentence = corpus.draw(random, true);
        var text: [corpus.longest + 1]u8 = undefined;
        text[0] = corpus.edge;
        @memcpy(text[1..][0..sentence.len], sentence.words[0..sentence.len]);
        const len = sentence.len + 1;
        var graph: graphs.Graph = .{ .arena = arena.allocator() };
        const seen = try net.read(&graph, try sentences.leaves(&graph, net.params), text[0..len]);
        for (0..len) |now| {
            try out.writeAll("\x1b[2J\x1b[H           head 1       head 2       head 3       head 4\n");
            for (text[0 .. now + 1], 0..) |word, before| {
                try out.print("{s:<9}", .{if (word == corpus.edge) "(start)" else corpus.vocabulary[word]});
                for (seen.shares) |id| {
                    const filled: usize = @round(10 * graph.at(id).values[now * len + before]);
                    try out.writeAll("  ");
                    for (0..10) |i| try out.writeAll(if (i < filled) "█" else "·");
                    try out.writeAll(" ");
                }
                try out.writeAll(if (before == now) "<- looks back\n" else "\n");
            }
            try pause(io, out, 900);
        }
        try pause(io, out, 1200);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion look-mode

// #region learn-mode
/// Networks with one head and with four learn side by side.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var one: Guesser = try .init(arena.allocator(), random, 1);
        var four: Guesser = try .init(arena.allocator(), random, 4);
        try out.writeAll("\x1b[2J\x1b[Hbatches   one head                four heads\n");
        for (0..20) |turn| {
            try out.print("{d:>7}", .{10 * turn});
            for ([_]*Guesser{ &one, &four }) |net| {
                const loss = try sentences.judge(&scratch, net, random, true, 200);
                try out.print("   {d:.2} ", .{loss});
                const filled: usize = @round(std.math.clamp(8 * (loss - corpus.floor()), 0, 16));
                for (0..16) |i| try out.writeAll(if (i < filled) "█" else "·");
                for (0..10) |i| _ = try sentences.batch(&scratch, net, random, 0.01, 10 * turn + i, 200);
            }
            try out.writeAll("\n");
            try pause(io, out, 60);
        }
        try out.print("\na full bar is 2 above the best possible, {d:.3}\n", .{corpus.floor()});
        try pause(io, out, 3000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion learn-mode

// #region write-mode
/// It writes one sentence after another.
fn write(io: std.Io, random: std.Random, out: *std.Io.Writer, net: Guesser) !void {
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var right: usize = 0;
    var many: usize = 0;
    while (true) {
        var buffer: [corpus.longest + 2]u8 = undefined;
        const words = try sentences.write(&scratch, &net, random, &buffer);
        for (words, 0..) |word, i| {
            try out.print("{s}{s}", .{ if (i == 0) "" else " ", corpus.vocabulary[word] });
            try pause(io, out, 90);
        }
        many += 1;
        right += @intFromBool(corpus.allows(words));
        try out.print(".{s}   \x1b[2m{d} of {d}\x1b[0m\n", .{ if (corpus.allows(words)) "" else "  \x1b[31mno sentence\x1b[0m", right, many });
        try pause(io, out, 250);
    }
}
// #endregion write-mode

test {
    _ = @import("heads.zig");
    _ = @import("attention.zig");
    _ = @import("memory.zig");
    _ = @import("recall.zig");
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
    _ = @import("mistakes.zig");
    _ = @import("network.zig");
    _ = @import("optimizer.zig");
    _ = @import("own.zig");
    _ = @import("photos.zig");
    _ = @import("plot.zig");
    _ = @import("rare.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("sight.zig");
    _ = @import("split.zig");
    _ = @import("steady.zig");
    _ = @import("taylor.zig");
    _ = @import("tokens.zig");
    _ = @import("training.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
