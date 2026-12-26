//! ai: artificial intelligence from the ground up. Step 28: a network with a memory, that reads word by word.
//! `zig build run` prints numbers. `zig build run -- read`, `back`, `learn` and `write` move until you press Ctrl+C.

const std = @import("std");
const corpus = @import("corpus.zig");
const memories = @import("memory.zig");
const training = @import("training.zig");
const Reader = memories.Reader;
const Recurrent = memories.Recurrent;
const Study = memories.Study;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, read, back, learn, write };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("read, back, learn or write\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => _ = try trained(init.io, arena, out, true),
        .read => try read(init.io, random, out, try trained(init.io, arena, out, false)),
        .back => try back(init.io, random, out, try trained(init.io, arena, out, false)),
        .learn => try learn(init.io, random, out),
        .write => try write(init.io, random, out, try trained(init.io, arena, out, false)),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region trained
/// The network from the file, or a new one that learns now and is kept. With `show`, it always learns, and says how it goes.
fn trained(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, show: bool) !Recurrent {
    var prng: std.Random.DefaultPrng = .init(28);
    const random = prng.random();
    const batches = 1000;
    var study: Study = try .init(arena, random, 8, batches);
    if (!show) {
        if (training.load(io, arena, "words.net", study.net.params)) return study.net else |err| if (err != error.FileNotFound) return err;
        try out.writeAll("it learns first, just this once\n");
        try out.flush();
    }
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var reader: Reader = try .init(arena, study.net);
    var weights: usize = 0;
    for (study.net.params) |param| weights += param.values.len;
    if (show) try out.print("{d} weights, a memory of {d} numbers\nbatches   what it learned   others   right sentences\n", .{ weights, reader.memory.len });
    while (study.done < batches) {
        _ = try study.batch(&scratch, random);
        if (show and study.done % 200 == 0) {
            const known = memories.judge(&reader, random, false, 2000);
            const others = memories.judge(&reader, random, true, 2000);
            try out.print("{d:>7} {d:>17.3} {d:>8.3} {d:>9} of 1000\n", .{ study.done, known, others, memories.allowed(&reader, random) });
            try out.flush();
        }
    }
    try training.save(io, arena, "words.net", study.net.params);
    if (show) {
        try out.print("the best possible: {d:.3}\n\n", .{corpus.floor()});
        for (0..5) |_| {
            var buffer: [corpus.longest + 1]u8 = undefined;
            try sentence(out, memories.write(&reader, random, &buffer));
            try out.writeAll("\n");
        }
    }
    return study.net;
}
// #endregion trained

fn sentence(out: *std.Io.Writer, words: []const u8) !void {
    for (words, 0..) |word, i| try out.print("{s}{s}", .{ if (i == 0) "" else " ", corpus.vocabulary[word] });
    try out.writeAll(".");
}

/// A bar that starts in the middle, for -1 to 1.
fn bar(out: *std.Io.Writer, value: f64) !void {
    const to: usize = @round(10 + 10 * std.math.clamp(value, -1, 1));
    for (0..21) |i| try out.writeAll(if (i == 10) "│" else if ((i > 10 and i <= to) or (i < 10 and i >= to)) "█" else " ");
}

// #region read-mode
/// Word by word: the memory, and what it expects next.
fn read(io: std.Io, random: std.Random, out: *std.Io.Writer, net: Recurrent) !void {
    var buffers: [2][64]f64 = undefined;
    var reader: Reader = .{ .net = net, .memory = buffers[0][0..8], .next = buffers[1][0..8] };
    while (true) {
        const words = corpus.draw(random, true);
        @memset(reader.memory, 0);
        for (0..words.len + 1) |i| {
            var chances: [corpus.vocabulary.len]f64 = undefined;
            reader.read(words.at(@as(isize, @intCast(i)) - 1), &chances);
            try out.writeAll("\x1b[2J\x1b[Hit has read: ");
            for (words.words[0..i]) |word| try out.print("{s} ", .{corpus.vocabulary[word]});
            try out.writeAll("\n\nits memory                 what could come next\n");
            for (reader.memory) |value| {
                const best = std.mem.findMax(f64, &chances);
                try bar(out, value);
                try out.print("      {s:<8} {d:>3.0}% ", .{ if (best == corpus.edge) "(end)" else corpus.vocabulary[best], 100 * chances[best] });
                for (0..@trunc(20 * chances[best])) |_| try out.writeAll("▒");
                try out.writeAll("\n");
                chances[best] = 0;
            }
            try pause(io, out, 1300);
        }
        try pause(io, out, 1000);
    }
}
// #endregion read-mode

// #region back-mode
/// It reads a sentence. Then the slope goes back, word by word, and gets a bar at each one.
fn back(io: std.Io, random: std.Random, out: *std.Io.Writer, net: Recurrent) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        const words = corpus.draw(random, true);
        const slopes = try memories.influence(arena.allocator(), net, words.words[0 .. words.len - 1], words.words[words.len - 1]);
        const most = slopes[std.mem.findMax(f64, slopes)];
        for (0..2 * slopes.len + 1) |turn| {
            try out.writeAll("\x1b[2J\x1b[H");
            for (slopes, 0..) |slope, i| {
                const forwards = turn < slopes.len;
                try out.print("{s:<9}", .{if (i <= turn) corpus.vocabulary[words.words[i]] else ""});
                if (!forwards and i + turn + 1 >= 2 * slopes.len) {
                    for (0..@max(1, @as(usize, @round(30 * slope / most)))) |_| try out.writeAll("█");
                    try out.print(" {d:.4}", .{slope});
                } else if (forwards and i == turn) try out.writeAll("↓");
                try out.writeAll("\n");
            }
            if (turn >= slopes.len) try out.print("\nnext came \"{s}\", and the slope goes back\n", .{corpus.vocabulary[words.words[words.len - 1]]});
            try pause(io, out, 450);
        }
        try pause(io, out, 2000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion back-mode

// #region learn-mode
/// A new network learns, and writes a sentence every few batches. Those that the grammar doesn't allow are red.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var study: Study = try .init(arena.allocator(), random, 8, 1000);
        var reader: Reader = try .init(arena.allocator(), study.net);
        try out.writeAll("\x1b[2J\x1b[Hbatches   loss\n");
        for (0..50) |turn| {
            // Often at the beginning, when the most happens.
            for (0..if (turn < 20) 5 else 30) |_| _ = try study.batch(&scratch, random);
            var buffer: [corpus.longest + 1]u8 = undefined;
            const words = memories.write(&reader, random, &buffer);
            try out.print("{d:>7} {d:>6.2}   {s}", .{ study.done, memories.judge(&reader, random, true, 200), if (corpus.allows(words)) "\x1b[32m" else "\x1b[31m" });
            try sentence(out, words);
            try out.writeAll("\x1b[0m\n");
            try pause(io, out, 200);
        }
        try pause(io, out, 3000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion learn-mode

// #region write-mode
/// It writes and writes, one word at a time.
fn write(io: std.Io, random: std.Random, out: *std.Io.Writer, net: Recurrent) !void {
    var buffers: [2][64]f64 = undefined;
    var reader: Reader = .{ .net = net, .memory = buffers[0][0..8], .next = buffers[1][0..8] };
    var right: usize = 0;
    var all: usize = 0;
    while (true) {
        var buffer: [corpus.longest + 1]u8 = undefined;
        const words = memories.write(&reader, random, &buffer);
        for (words, 0..) |word, i| {
            try out.print("{s}{s}", .{ if (i == 0) "" else " ", corpus.vocabulary[word] });
            try pause(io, out, 90);
        }
        all += 1;
        right += @intFromBool(corpus.allows(words));
        try out.print(".{s}   \x1b[2m{d} of {d}\x1b[0m\n", .{ if (corpus.allows(words)) "" else "  \x1b[31mno sentence\x1b[0m", right, all });
        try pause(io, out, 250);
    }
}
// #endregion write-mode

test {
    _ = corpus;
    _ = memories;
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
