//! ai: artificial intelligence from the ground up. Step 36: the order of adjectives, a rule nobody is taught.
//! `zig build run` trains four networks and compares them with counting. `write`, `judge`, `ladder` and `unseen`
//! move until you press Ctrl+C.

const std = @import("std");
const adjectives = @import("adjectives.zig");
const graphs = @import("graph.zig");
const order = @import("order.zig");
const sentences = @import("sentences.zig");
const training = @import("training.zig");
const Gpt = @import("gpt.zig").Gpt;

const batches = 800;

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, write, judge, ladder, unseen };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("write, judge, ladder or unseen\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .write => try writeMode(init.io, arena, random, out),
        .judge => try judgeMode(init.io, arena, random, out),
        .ladder => try ladderMode(init.io, arena, random, out),
        .unseen => try unseenMode(init.io, arena, random, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

fn name(word: u8) []const u8 {
    return adjectives.vocabulary[word];
}

// #region all
/// One network and one table, learning from the same phrases.
const Pupil = struct {
    seed: u64,
    seen: [3]f64 = @splat(0),
    unseen: f64 = 0,
    table_seen: f64 = 0,
    table_unseen: f64 = 0,
    wrong_rungs: usize = 0,

    fn go(pupil: *Pupil) void {
        pupil.study() catch |err| std.debug.panic("{t}", .{err});
    }

    fn study(pupil: *Pupil) !void {
        var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer arena.deinit();
        var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer scratch.deinit();
        var prng: std.Random.DefaultPrng = .init(pupil.seed);
        const random = prng.random();
        var net: Gpt = try .init(arena.allocator(), random, order.options);
        for (0..batches) |done| _ = try order.batch(&scratch, &net, random, done, batches);

        for (&pupil.seen, 2..) |*share, many| {
            defer _ = scratch.reset(.retain_capacity);
            share.* = try order.judges(&net, scratch.allocator(), random, false, many, 400);
        }
        _ = scratch.reset(.retain_capacity);
        pupil.unseen = try order.judges(&net, scratch.allocator(), random, true, 0, 400);

        const table: adjectives.Table = try .init(arena.allocator());
        table.learn(random, batches * 32);
        pupil.table_seen = order.tells(table, random, false, 3, 400);
        pupil.table_unseen = order.tells(table, random, true, 0, 400);

        _ = scratch.reset(.retain_capacity);
        var rungs: [adjectives.kinds][adjectives.kinds]f64 = undefined;
        try order.ladder(&net, scratch.allocator(), &rungs);
        for (rungs, 0..) |row, earlier| for (row, 0..) |share, later| {
            if (earlier == later) continue;
            const wants: f64 = if (earlier < later) 1 else 0;
            pupil.wrong_rungs += @intFromBool(@abs(share - wants) > 0.5);
        };
    }
};

fn all(out: *std.Io.Writer) !void {
    var pupils: [4]Pupil = undefined;
    var threads: [pupils.len]std.Thread = undefined;
    for (&threads, &pupils, 36..) |*thread, *pupil, seed| {
        pupil.* = .{ .seed = seed };
        thread.* = try .spawn(.{}, Pupil.go, .{pupil});
    }
    for (threads) |thread| thread.join();

    try out.writeAll("the right order picked, of two\n\n              network                          counting\nnetwork  2 adj  3 adj  4 adj  kinds never seen   seen  never seen\n");
    for (pupils, 1..) |pupil, number| try out.print("{d:>7} {d:>5.0}% {d:>6.0}% {d:>6.0}% {d:>17.0}% {d:>6.0}% {d:>11.0}%\n", .{
        number, 100 * pupil.seen[0], 100 * pupil.seen[1], 100 * pupil.seen[2], 100 * pupil.unseen, 100 * pupil.table_seen, 100 * pupil.table_unseen,
    });
    try out.writeAll("\nof the 56 pairs of kinds, how many the network has the wrong way round\n");
    for (pupils, 1..) |pupil, number| try out.print("{d:>7} {d:>5}\n", .{ number, pupil.wrong_rungs });
}
// #endregion all

/// A network that knows the order, from the file, or trained now and kept.
fn trained(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !Gpt {
    var prng: std.Random.DefaultPrng = .init(36);
    var net: Gpt = try .init(arena, prng.random(), order.options);
    if (training.load(io, arena, "order.net", net.params)) return net else |err| if (err != error.FileNotFound) return err;
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    for (0..batches) |done| {
        _ = try order.batch(&scratch, &net, prng.random(), done, batches);
        if (done % 40 == 0) {
            try out.print("\rit learns first, just this once: {d}%", .{100 * done / batches});
            try out.flush();
        }
    }
    try training.save(io, arena, "order.net", net.params);
    return net;
}

// #region write-mode
/// The trained writer makes phrases of its own. Every one should be in the right order.
fn writeMode(io: std.Io, arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer) !void {
    const net = try trained(io, arena, out);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var good: usize = 0;
    var count: usize = 0;
    while (true) {
        defer _ = scratch.reset(.retain_capacity);
        var graph: graphs.Graph = .{ .arena = scratch.allocator() };
        const own = try sentences.leaves(&graph, net.params);
        var phrase: adjectives.Phrase = .{};
        var text: [8]u8 = @splat(adjectives.edge);
        for (1..text.len) |len| {
            const scores = graph.at(try net.scores(&graph, own, text[0..len]));
            const row = scores.values[(len - 1) * scores.cols ..];
            var left = random.float(f64);
            var word: u8 = adjectives.edge;
            for (0..adjectives.vocabulary.len) |i| {
                left -= graphs.share(row, i);
                if (left < 0) {
                    word = @intCast(i);
                    break;
                }
            }
            if (word == adjectives.edge or len == text.len - 1) break;
            text[len] = word;
            phrase.words[len - 1] = word;
            phrase.len = len;
        }
        count += 1;
        const right = phrase.len > 2 and adjectives.allows(phrase);
        good += @intFromBool(right);
        try out.print("\x1b[2J\x1b[Hthe network writes\n\n  ", .{});
        try phrase.text(out);
        try out.print("\n\n{s}\n\n{d} of {d} in the right order\n", .{
            if (right) "\x1b[32mthe order is right\x1b[0m" else "\x1b[31mnot a phrase in the right order\x1b[0m",
            good,
            count,
        });
        try pause(io, out, 1200);
    }
}
// #endregion write-mode

// #region judge-mode
/// Two orders of the same words, and how surprised the network is by each.
fn judgeMode(io: std.Io, arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer) !void {
    const net = try trained(io, arena, out);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        defer _ = scratch.reset(.retain_capacity);
        var graph: graphs.Graph = .{ .arena = scratch.allocator() };
        const own = try sentences.leaves(&graph, net.params);
        const right = adjectives.inOrder(random, 2 + random.uintLessThan(usize, 3));
        const wrong = adjectives.swapped(random, right);
        try out.writeAll("\x1b[2J\x1b[Hwhich one sounds like English?\n\n");
        var best: f64 = -1e9;
        var chosen: usize = 0;
        var surprises: [2]f64 = undefined;
        for ([_]adjectives.Phrase{ right, wrong }, 0..) |phrase, i| {
            surprises[i] = try order.surprise(&net, &graph, own, phrase);
            if (surprises[i] > best) {
                best = surprises[i];
                chosen = i;
            }
        }
        for ([_]adjectives.Phrase{ right, wrong }, 0..) |phrase, i| {
            try out.print("  {s} ", .{if (i == chosen) "→" else " "});
            try phrase.text(out);
            try out.print("\n     {d:.2}\n", .{surprises[i]});
        }
        try out.print("\n{s}\n", .{if (chosen == 0) "\x1b[32mit picks the right order\x1b[0m" else "\x1b[31mit picks the wrong one\x1b[0m"});
        try pause(io, out, 1600);
    }
}
// #endregion judge-mode

// #region ladder-mode
/// The eight kinds against each other. Below the line it should be full, above it empty.
fn ladderMode(io: std.Io, arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer) !void {
    _ = random;
    const net = try trained(io, arena, out);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var rungs: [adjectives.kinds][adjectives.kinds]f64 = undefined;
    try order.ladder(&net, scratch.allocator(), &rungs);
    while (true) {
        for (0..adjectives.kinds + 1) |upto| {
            try out.writeAll("\x1b[2J\x1b[Hhow often the network puts the row's kind before the column's\n\n          ");
            for (0..adjectives.kinds) |later| try out.print("{s:>5}", .{@tagName(@as(adjectives.Kind, @fromBackingInt(@intCast(later))))[0..@min(4, @tagName(@as(adjectives.Kind, @fromBackingInt(@intCast(later)))).len)]});
            try out.writeAll("\n");
            for (rungs, 0..) |row, earlier| {
                if (earlier >= upto) break;
                try out.print("{s:>9} ", .{@tagName(@as(adjectives.Kind, @fromBackingInt(@intCast(earlier))))});
                for (row, 0..) |share, later| {
                    if (earlier == later) try out.writeAll("    ·") else try out.print("{d:>4.0}%", .{100 * share});
                }
                try out.writeAll("\n");
            }
            try pause(io, out, 500);
        }
        try pause(io, out, 2500);
    }
}
// #endregion ladder-mode

// #region unseen-mode
/// The two pairs of kinds that never stood together, and what each judge makes of them.
fn unseenMode(io: std.Io, arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer) !void {
    const net = try trained(io, arena, out);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const table: adjectives.Table = try .init(arena);
    table.learn(random, batches * 32);
    var counts: [2][2]usize = @splat(@splat(0));
    while (true) {
        for (0..40) |i| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: graphs.Graph = .{ .arena = scratch.allocator() };
            const own = try sentences.leaves(&graph, net.params);
            const right = adjectives.onlyHeld(random, i % adjectives.held.len);
            const wrong = adjectives.swapped(random, right);
            const by_net = try order.prefers(&net, &graph, own, right, wrong);
            const by_table = table.says(random, right) and !table.says(random, wrong);
            counts[0][@intFromBool(by_net)] += 1;
            counts[1][@intFromBool(by_table)] += 1;
            try out.writeAll("\x1b[2J\x1b[Hkinds that never stood together while training\n\n  ");
            try right.text(out);
            try out.writeAll("\n  ");
            try wrong.text(out);
            try out.writeAll("\n\n");
            for ([_][]const u8{ "network ", "counting" }, counts) |who, count| {
                const all_tries: f64 = @floatFromInt(count[0] + count[1]);
                try out.print("{s} ", .{who});
                for (0..@round(40 * @as(f64, @floatFromInt(count[1])) / all_tries)) |_| try out.writeAll("█");
                try out.print(" {d} of {d}\n", .{ count[1], count[0] + count[1] });
            }
            try pause(io, out, 500);
        }
        try pause(io, out, 2000);
        counts = @splat(@splat(0));
    }
}
// #endregion unseen-mode

test {
    _ = adjectives;
    _ = order;
    _ = @import("stories.zig");
    _ = @import("gpt.zig");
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
