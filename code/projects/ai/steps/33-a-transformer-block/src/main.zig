//! ai: artificial intelligence from the ground up. Step 33: a transformer block, and what each of its parts is good for.
//! `zig build run` prints numbers. `zig build run -- copy`, `pass`, `tower` and `learn` move until you press Ctrl+C.

const std = @import("std");
const attention = @import("attention.zig");
const blocks = @import("block.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const training = @import("training.zig");
const Stack = blocks.Stack;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, copy, pass, tower, learn };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("copy, pass, tower or learn\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .copy => try copy(init.io, random, out, try trained(init.io, arena, out)),
        .pass => try pass(init.io, random, out),
        .tower => try tower(init.io, random, out),
        .learn => try learn(init.io, random, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region all
/// The average of four networks.
const Score = struct {
    title: []const u8,
    task: blocks.Task,
    depth: usize,
    options: blocks.Options = .{},
    right: f64 = 0,

    fn measure(score: *Score) void {
        score.four() catch |err| std.debug.panic("{t}", .{err});
    }

    fn four(score: *Score) !void {
        var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer arena.deinit();
        var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer scratch.deinit();
        const batches: usize = if (score.task == .pattern) 1000 else 600;
        for (0..4) |seed| {
            var prng: std.Random.DefaultPrng = .init(33 + seed);
            const random = prng.random();
            var net: Stack = try .init(arena.allocator(), random, score.depth, score.task, score.options);
            for (0..batches) |done| _ = try net.batch(&scratch, random, 0.01, done, batches);
            score.right += try net.right(&scratch, random, 300) / 4;
        }
    }
};

fn all(out: *std.Io.Writer) !void {
    var scores = [_]Score{
        .{ .title = "one block", .task = .pattern, .depth = 1 },
        .{ .title = "two blocks", .task = .pattern, .depth = 2 },
        .{ .title = "two, without the way past", .task = .pattern, .depth = 2, .options = .{ .past = false } },
        .{ .title = "two, without levelling", .task = .pattern, .depth = 2, .options = .{ .level = false } },
        .{ .title = "one block", .task = .sums, .depth = 1 },
        .{ .title = "one, without thinking", .task = .sums, .depth = 1, .options = .{ .think = false } },
    };
    var threads: [scores.len]std.Thread = undefined;
    for (&threads, &scores) |*thread, *score| thread.* = try .spawn(.{}, Score.measure, .{score});
    for (threads) |thread| thread.join();
    for (scores, 0..) |score, i| {
        if (i == 0 or score.task != scores[i - 1].task) try out.print("{s}\n", .{if (score.task == .pattern) "a pattern that comes again" else "\nthe sum of the last three"});
        try out.print("  {s:<27} {d:>3.0}% right\n", .{ score.title, 100 * score.right });
    }
    try out.writeAll("\nhow long a word's vector is, before any learning\nblocks   levelled   not levelled\n");
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(60);
    var long: [2][24]f64 = undefined;
    for (&long, [_]bool{ true, false }) |*lengths, level| try blocks.lengths(arena.allocator(), prng.random(), level, lengths);
    for ([_]usize{ 1, 4, 8, 16, 24 }) |depth| try out.print("{d:>6} {d:>10.1} {d:>14.1}\n", .{ depth, long[0][depth - 1], long[1][depth - 1] });
}
// #endregion all

/// Two blocks that copy patterns, from the file, or trained now and kept.
fn trained(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !Stack {
    var prng: std.Random.DefaultPrng = .init(33);
    var net: Stack = try .init(arena, prng.random(), 2, .pattern, .{});
    if (training.load(io, arena, "copy.net", net.params)) return net else |err| if (err != error.FileNotFound) return err;
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    for (0..1000) |done| {
        _ = try net.batch(&scratch, prng.random(), 0.01, done, 1000);
        if (done % 50 == 0) {
            try out.print("\rit learns first, just this once: {d}%", .{done / 10});
            try out.flush();
        }
    }
    try training.save(io, arena, "copy.net", net.params);
    return net;
}

// #region copy-mode
/// Reads a pattern letter by letter. You see where the first and the second block look most.
fn copy(io: std.Io, random: std.Random, out: *std.Io.Writer, net: Stack) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        var text: [Stack.len]u8 = undefined;
        const first = Stack.fill(.pattern, random, &text);
        var graph: graphs.Graph = .{ .arena = arena.allocator() };
        const read = try net.read(&graph, try sentences.leaves(&graph, net.params), &text);
        for (0..text.len - 1) |now| {
            try out.writeAll("\x1b[2J\x1b[Htext     ");
            for (text[0 .. now + 1]) |word| try out.print(" {c}", .{'A' + word});
            for (read.shares, 1..) |heads, number| {
                try out.print("\nblock {d}  ", .{number});
                for (0..now + 1) |before| {
                    var most: f64 = 0;
                    for (heads) |id| most = @max(most, graph.at(id).values[now * text.len + before]);
                    try out.print(" {s}", .{if (most > 0.6) "█" else if (most > 0.3) "▒" else "·"});
                }
            }
            const guess = std.mem.findMax(f64, graph.at(read.scores).values[now * Stack.words ..][0..Stack.words]);
            const known = now >= first;
            try out.print("\n\nit says: {c}   next is: {c}   {s}\n", .{
                @as(u8, @intCast('A' + guess)),
                'A' + text[now + 1],
                if (!known) "nobody could know yet" else if (guess == text[now + 1]) "\x1b[32mright\x1b[0m" else "\x1b[31mwrong\x1b[0m",
            });
            try pause(io, out, 500);
        }
        try pause(io, out, 1200);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion copy-mode

// #region pass-mode
/// The vector of one word on its way through six new blocks. Each one only adds a little.
fn pass(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        const net: Stack = try .init(arena.allocator(), random, 6, .pattern, .{});
        var graph: graphs.Graph = .{ .arena = arena.allocator() };
        const own = try sentences.leaves(&graph, net.params);
        var text: [Stack.len]u8 = undefined;
        _ = Stack.fill(.pattern, random, &text);
        var vectors = try graph.dot(try attention.oneHot(&graph, &text, Stack.words), own[0]);
        for (0..7) |done| {
            try out.print("\x1b[2J\x1b[Hafter {d} blocks\n\n", .{done});
            const grid = graph.at(vectors);
            for (grid.values[grid.values.len - grid.cols ..]) |v| {
                const to: usize = @round(std.math.clamp(20 + 4 * v, 0, 40));
                for (0..41) |i| try out.writeAll(if (i == 20) "│" else if ((i > 20 and i <= to) or (i < 20 and i >= to)) "█" else " ");
                try out.writeAll("\n");
            }
            try pause(io, out, 900);
            if (done < 6) {
                const size = net.blocks[done].params.len;
                vectors = (try net.blocks[done].pass(&graph, own[1 + done * size ..][0..size], vectors)).words;
            }
        }
        try pause(io, out, 800);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion pass-mode

// #region tower-mode
/// How long the vectors get, block after block. Two squares more on a bar are ten times as much.
fn tower(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        var long: [2][24]f64 = undefined;
        for (&long, [_]bool{ true, false }) |*lengths, level| try blocks.lengths(arena.allocator(), random, level, lengths);
        try out.writeAll("\x1b[2J\x1b[Hblock   levelled                   not levelled\n");
        for (long[0], long[1], 1..) |with, without, depth| {
            try out.print("{d:>5}   ", .{depth});
            for ([_]f64{ with, without }) |length| {
                const filled: usize = @round(std.math.clamp(2 * @log10(length), 0, 14));
                for (0..14) |i| try out.writeAll(if (i < filled) "█" else " ");
                try out.print(" {d:<11.0}", .{length});
            }
            try out.writeAll("\n");
            try pause(io, out, 130);
        }
        try pause(io, out, 2000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion tower-mode

// #region learn-mode
/// One block and two blocks learn to go on with a pattern, side by side.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var nets: [2]Stack = undefined;
        for (&nets, 1..) |*net, depth| net.* = try .init(arena.allocator(), random, depth, .pattern, .{});
        for (0..41) |turn| {
            try out.print("\x1b[2J\x1b[Hafter {d} batches\n\nblocks   right answers\n", .{25 * turn});
            for (&nets, 1..) |*net, depth| {
                const right = try net.right(&scratch, random, 40);
                try out.print("{d:>6}   ", .{depth});
                for (0..40) |i| try out.writeAll(if (@as(f64, @floatFromInt(i)) < 40 * right) "█" else "·");
                try out.print(" {d:.0}%\n", .{100 * right});
            }
            try out.flush();
            for (&nets) |*net| for (0..25) |i| {
                _ = try net.batch(&scratch, random, 0.01, 25 * turn + i, 1025);
            };
        }
        try pause(io, out, 3000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion learn-mode

test {
    _ = blocks;
    _ = @import("places.zig");
    _ = @import("sentences.zig");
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
