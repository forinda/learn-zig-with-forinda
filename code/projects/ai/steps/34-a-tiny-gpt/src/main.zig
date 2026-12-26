//! ai: artificial intelligence from the ground up. Step 34: a tiny GPT, and the checks that show it's right.
//! `zig build run` runs the checks. `zig build run -- write`, `learn`, `heart` and `peek` move until you press Ctrl+C.

const std = @import("std");
const corpus = @import("corpus.zig");
const gpts = @import("gpt.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const training = @import("training.zig");
const Gpt = gpts.Gpt;

const batches = 1000;
const rate = 0.01;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, write, learn, heart, peek };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("write, learn, heart or peek\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .write => try write(init.io, random, out, try trained(init.io, arena, out)),
        .learn => try learn(init.io, random, out),
        .heart => try heart(init.io, random, out),
        .peek => try peek(init.io, random, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region all
/// One network, trained and judged. Four of them learn side by side.
const Pupil = struct {
    seed: u64,
    before: f64 = 0,
    heart: f64 = 0,
    heart_floor: f64 = 0,
    known: f64 = 0,
    others: f64 = 0,
    right: usize = 0,
    /// How likely "recover" is after "the rider can", when that sentence was for learning, and when it was held out.
    recovers: [2]f64 = @splat(0),
    lines: [3][]const u8 = undefined,

    fn go(pupil: *Pupil) void {
        pupil.study() catch |err| std.debug.panic("{t}", .{err});
    }

    fn study(pupil: *Pupil) !void {
        const arena = std.heap.page_allocator;
        var scratch: std.heap.ArenaAllocator = .init(arena);
        defer scratch.deinit();
        var prng: std.Random.DefaultPrng = .init(pupil.seed);
        const random = prng.random();

        // First a few sentences by heart, with a network of its own.
        var small: Gpt = try .init(arena, random, .{});
        var list: [4]corpus.Sentence = undefined;
        gpts.few(random, &list);
        for (0..300) |_| pupil.heart = try sentences.study(&scratch, &small, &list, rate);
        pupil.heart_floor = gpts.heartFloor(&list);

        var gpt: Gpt = try .init(arena, random, .{});
        pupil.before = try sentences.judge(&scratch, &gpt, random, true, 100);
        for (0..batches) |done| _ = try sentences.batch(&scratch, &gpt, random, rate, done, batches);
        pupil.known = try sentences.judge(&scratch, &gpt, random, false, 2000);
        pupil.others = try sentences.judge(&scratch, &gpt, random, true, 2000);
        pupil.right = try sentences.allowed(&scratch, &gpt, random, 1000);
        try pupil.short(&gpt, &scratch);
        for (&pupil.lines) |*line| {
            var buffer: [corpus.longest + 2]u8 = undefined;
            var text: std.ArrayList(u8) = .empty;
            for (try sentences.write(&scratch, &gpt, random, &buffer)) |word| try text.print(arena, "{s} ", .{corpus.vocabulary[word]});
            line.* = text.items;
        }
    }

    /// Asks about all 48 sentences like "the rider can recover".
    fn short(pupil: *Pupil, gpt: *const Gpt, scratch: *std.heap.ArenaAllocator) !void {
        const recover = corpus.find("recover").?;
        var counts: [2]f64 = @splat(0);
        for (1..4) |determiner| for (8..16) |noun| for (20..22) |auxiliary| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: graphs.Graph = .{ .arena = scratch.allocator() };
            const text = [_]u8{ corpus.edge, @intCast(determiner), @intCast(noun), @intCast(auxiliary) };
            const scores = graph.at(try gpt.scores(&graph, try sentences.leaves(&graph, gpt.params), &text));
            const which = @intFromBool(std.hash.Crc32.hash(&.{ text[1], text[2], text[3], recover }) % 5 == 0);
            pupil.recovers[which] += graphs.share(scores.values[3 * scores.cols ..], recover);
            counts[which] += 1;
        };
        for (&pupil.recovers, counts) |*sum, count| sum.* /= count;
    }
};

fn all(out: *std.Io.Writer) !void {
    var pupils: [4]Pupil = undefined;
    var threads: [pupils.len]std.Thread = undefined;
    for (&threads, &pupils, 34..) |*thread, *pupil, seed| {
        pupil.* = .{ .seed = seed };
        thread.* = try .spawn(.{}, Pupil.go, .{pupil});
    }
    for (threads) |thread| thread.join();
    try out.print("untrained: loss {d:.3}, and ln 24 is {d:.3}\n\nfour sentences by heart\nnetwork    loss   at best\n", .{ pupils[0].before, @log(24.0) });
    for (pupils, 1..) |pupil, number| try out.print("{d:>7} {d:>7.3} {d:>9.3}\n", .{ number, pupil.heart, pupil.heart_floor });
    try out.writeAll("\nthe whole grammar\nnetwork   known sentences   others   allowed, of 1000\n");
    for (pupils, 1..) |pupil, number| try out.print("{d:>7} {d:>17.3} {d:>8.3} {d:>18}\n", .{ number, pupil.known, pupil.others, pupil.right });
    try out.print("grammar {d:>17.3} {d:>8.3} {d:>18}\n\n\"recover\" after \"the rider can\"\nnetwork   known   held out\n", .{ corpus.floor(), corpus.floor(), 1000 });
    for (pupils, 1..) |pupil, number| try out.print("{d:>7} {d:>6.0}% {d:>9.0}%\n", .{ number, 100 * pupil.recovers[0], 100 * pupil.recovers[1] });
    try out.writeAll("\nnetwork 1 writes\n");
    for (pupils[0].lines) |line| try out.print("  {s}\n", .{line});
}
// #endregion all

/// A network that knows the grammar, from the file, or trained now and kept.
fn trained(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !Gpt {
    var prng: std.Random.DefaultPrng = .init(34);
    var gpt: Gpt = try .init(arena, prng.random(), .{});
    if (training.load(io, arena, "gpt.net", gpt.params)) return gpt else |err| if (err != error.FileNotFound) return err;
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    for (0..batches) |done| {
        _ = try sentences.batch(&scratch, &gpt, prng.random(), rate, done, batches);
        if (done % 50 == 0) {
            try out.print("\rit learns first, just this once: {d}%", .{100 * done / batches});
            try out.flush();
        }
    }
    try training.save(io, arena, "gpt.net", gpt.params);
    return gpt;
}

// #region write-mode
/// Writes one sentence after another, and shows the six most likely words each time.
fn write(io: std.Io, random: std.Random, out: *std.Io.Writer, gpt: Gpt) !void {
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var buffer: [corpus.longest + 2]u8 = undefined;
        const sentence = try sentences.write(&scratch, &gpt, random, &buffer);
        for (0..sentence.len + 1) |len| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: graphs.Graph = .{ .arena = scratch.allocator() };
            const scores = graph.at(try gpt.scores(&graph, try sentences.leaves(&graph, gpt.params), buffer[0 .. len + 1]));
            const last = scores.values[len * scores.cols ..];
            try out.writeAll("\x1b[2J\x1b[H");
            for (sentence[0..len]) |word| try out.print("{s} ", .{corpus.vocabulary[word]});
            try out.writeAll("…\n\n");
            var used: [corpus.vocabulary.len]bool = @splat(false);
            for (0..6) |_| {
                var best: usize = 0;
                while (used[best]) best += 1;
                for (last, used, 0..) |score, gone, word| if (!gone and score > last[best]) {
                    best = word;
                };
                used[best] = true;
                const chance = graphs.share(last, best);
                try out.print("{s:>8} {d:>3.0}% ", .{ if (best == corpus.edge) "(end)" else corpus.vocabulary[best], 100 * chance });
                for (0..@round(40 * chance)) |_| try out.writeAll("█");
                try out.writeAll("\n");
            }
            try pause(io, out, 700);
        }
        try out.print("\n{s}\n", .{if (corpus.allows(sentence)) "\x1b[32mthe grammar allows it\x1b[0m" else "\x1b[31mthe grammar doesn't allow it\x1b[0m"});
        try pause(io, out, 1200);
    }
}
// #endregion write-mode

/// A loss as a bar from 0 to 3.2, with a line where it can't get any lower.
fn bar(out: *std.Io.Writer, loss: f64, floor: f64) !void {
    const line: usize = @round(15 * floor);
    for (0..48) |i| try out.writeAll(if (i == line) "│" else if (@as(f64, @floatFromInt(i)) < 15 * loss) "█" else " ");
    try out.print(" {d:.3}\n", .{loss});
}

// #region learn-mode
/// The loss comes down to the grammar's own, and the sentences get better.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var gpt: Gpt = try .init(arena.allocator(), random, .{});
        for (0..51) |turn| {
            try out.print("\x1b[2J\x1b[Hafter {d} batches, on sentences it hasn't learned from\n\n", .{20 * turn});
            try bar(out, try sentences.judge(&scratch, &gpt, random, true, 100), corpus.floor());
            try out.writeAll("\n");
            for (0..5) |_| {
                var buffer: [corpus.longest + 2]u8 = undefined;
                const sentence = try sentences.write(&scratch, &gpt, random, &buffer);
                try out.writeAll(if (corpus.allows(sentence)) "\x1b[32m✓\x1b[0m " else "\x1b[31m✗\x1b[0m ");
                for (sentence) |word| try out.print("{s} ", .{corpus.vocabulary[word]});
                try out.writeAll("\n");
            }
            try pause(io, out, 150);
            for (0..20) |i| _ = try sentences.batch(&scratch, &gpt, random, rate, 20 * turn + i, 1020);
        }
        try pause(io, out, 3000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion learn-mode

// #region heart-mode
/// Four sentences by heart. The line is as far as it can get, because nobody knows which sentence comes.
fn heart(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var gpt: Gpt = try .init(arena.allocator(), random, .{});
        var list: [4]corpus.Sentence = undefined;
        gpts.few(random, &list);
        for (0..151) |done| {
            const loss = try sentences.study(&scratch, &gpt, &list, rate);
            if (done % 3 != 0) continue;
            try out.print("\x1b[2J\x1b[Hstep {d}, always the same four sentences\n\n", .{done});
            try bar(out, loss, gpts.heartFloor(&list));
            try out.writeAll("\n");
            for (list) |sentence| {
                for (sentence.words[0..sentence.len]) |word| try out.print("{s} ", .{corpus.vocabulary[word]});
                try out.writeAll("\n");
            }
            try pause(io, out, 60);
        }
        try pause(io, out, 2000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion heart-mode

// #region peek-mode
/// A right network and one that peeks. Only one of them stops at the line.
fn peek(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var good: Gpt = try .init(arena.allocator(), random, .{});
        var bad: gpts.Peeker = .init(try .init(arena.allocator(), random, .{}));
        for (0..31) |turn| {
            try out.print("\x1b[2J\x1b[Hafter {d} batches. The line is the grammar's own loss\n\n  right ", .{10 * turn});
            try bar(out, try sentences.judge(&scratch, &good, random, true, 100), corpus.floor());
            try out.writeAll("  peeks ");
            try bar(out, try sentences.judge(&scratch, &bad, random, true, 100), corpus.floor());
            try pause(io, out, 150);
            for (0..10) |i| {
                _ = try sentences.batch(&scratch, &good, random, rate, 10 * turn + i, 310);
                _ = try sentences.batch(&scratch, &bad, random, rate, 10 * turn + i, 310);
            }
        }
        try pause(io, out, 3000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion peek-mode

test {
    _ = gpts;
    _ = @import("block.zig");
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
