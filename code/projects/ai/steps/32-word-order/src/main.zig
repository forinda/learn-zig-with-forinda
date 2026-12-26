//! ai: artificial intelligence from the ground up. Step 32: marks for the place of a word, learned or turned.
//! `zig build run` prints numbers. `zig build run -- shuffle`, `turn`, `peak` and `learn` move until you press Ctrl+C.

const std = @import("std");
const Graph = @import("graph.zig").Graph;
const places = @import("places.zig");
const Echo = places.Echo;
const Places = places.Places;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, shuffle, turn, peak, learn };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("shuffle, turn, peak or learn\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .shuffle => try shuffle(init.io, random, out),
        .turn => try turn(init.io, out),
        .peak => try peak(init.io, out),
        .learn => try learn(init.io, random, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region all
const lengths = [_]usize{ Echo.trained, 2 * Echo.trained, 4 * Echo.trained };

/// The averages of eight networks, for each length of text.
const Score = struct {
    places: Places,
    right: [lengths.len]f64 = @splat(0),

    fn measure(score: *Score) void {
        score.eight() catch |err| std.debug.panic("{t}", .{err});
    }

    fn eight(score: *Score) !void {
        var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer arena.deinit();
        var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
        defer scratch.deinit();
        for (0..8) |seed| {
            var prng: std.Random.DefaultPrng = .init(32 + seed);
            const random = prng.random();
            var net: Echo = try .init(arena.allocator(), random, score.places);
            for (0..300) |done| _ = try net.batch(&scratch, random, done, 300);
            for (&score.right, lengths) |*right, len| right.* += try net.right(&scratch, random, len) / 8;
        }
    }
};

fn all(out: *std.Io.Writer) !void {
    var scores = [_]Score{ .{ .places = .none }, .{ .places = .learned }, .{ .places = .turned } };
    var threads: [scores.len]std.Thread = undefined;
    for (&threads, &scores) |*thread, *score| thread.* = try .spawn(.{}, Score.measure, .{score});
    for (threads) |thread| thread.join();
    try out.writeAll("which word stood three places before?\nplaces     24 words, as in training   48 words   96 words\n");
    for (scores) |score| {
        try out.print("{s:<10} {d:>23.0}% {d:>9.0}% {d:>9.0}%\n", .{ @tagName(score.places), 100 * score.right[0], 100 * score.right[1], 100 * score.right[2] });
    }
}
// #endregion all

// #region shuffle-mode
/// The words before the last one change places. What does the last one find, without marks and with them?
fn shuffle(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const names = [_][]const u8{ "dog", "bites", "man", "today" };
    const nets = [_]Echo{ try .init(arena.allocator(), random, .none), try .init(arena.allocator(), random, .turned) };
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var text = [_]u8{ 0, 1, 2, 3 };
    while (true) {
        try out.writeAll("\x1b[2J\x1b[H");
        for (text) |word| try out.print("{s} ", .{names[word]});
        for (nets, [_][]const u8{ "without marks", "with marks" }) |net, title| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: Graph = .{ .arena = scratch.allocator() };
            const read = try net.read(&graph, try @import("sentences.zig").leaves(&graph, &net.params), &text);
            const scores = graph.at(read.scores).values[3 * Echo.words ..];
            try out.print("\n\n\"today\" finds, {s}:\n", .{title});
            for (scores[0..5]) |score| {
                const filled: usize = @round(std.math.clamp(15 + 10 * score, 0, 30));
                for (0..31) |i| try out.writeAll(if (i == filled) "●" else if (i == 15) "│" else "·");
                try out.writeAll("\n");
            }
        }
        random.shuffle(u8, text[0..3]);
        try pause(io, out, 1200);
    }
}
// #endregion shuffle-mode

// #region turn-mode
/// A question and a label, three places apart, move through a text. Each pair of numbers is an arrow.
fn turn(io: std.Io, out: *std.Io.Writer) !void {
    const arrows = [_][]const u8{ "→", "↗", "↑", "↖", "←", "↙", "↓", "↘" };
    var place: usize = 3;
    while (true) : (place = if (place == 40) 3 else place + 1) {
        try out.print("\x1b[2J\x1b[Hthe question stands at place {d}, the label at {d}\n\npair   question   label   between them\n", .{ place, place - 3 });
        for (0..4) |pair| {
            const angles = [_]f64{ Graph.angle(place, pair, 4), Graph.angle(place - 3, pair, 4) };
            var signs: [2][]const u8 = undefined;
            for (&signs, angles) |*sign, angle| {
                const eighths: usize = @round(@mod(angle, std.math.tau) / std.math.tau * 8);
                sign.* = arrows[eighths % 8];
            }
            try out.print("{d:>4}       {s}         {s}     {d:>6.0}°\n", .{ pair + 1, signs[0], signs[1], (angles[0] - angles[1]) * 180.0 / std.math.pi });
        }
        try pause(io, out, 400);
    }
}
// #endregion turn-mode

// #region peak-mode
/// How well a question for "three places back" fits each distance, with more and more pairs.
fn peak(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (1..9) |pairs| {
        try out.print("\x1b[2J\x1b[Hthe question looks for three places back, with {d} pairs\n\n", .{pairs});
        for (0..24) |distance| {
            var fit: f64 = 0;
            for (0..pairs) |pair| fit += @cos(Graph.angle(distance, pair, 8) - Graph.angle(3, pair, 8)) / @as(f64, @floatFromInt(pairs));
            try out.print("{d:>3} back ", .{distance});
            for (0..@round(20 + 20 * fit)) |_| try out.writeAll(if (distance == 3) "█" else "▒");
            try out.writeAll("\n");
        }
        try pause(io, out, 1100);
    };
}
// #endregion peak-mode

// #region learn-mode
/// The three ways learn side by side. Each has two bars: texts as in training, and texts four times as long.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        var nets: [3]Echo = undefined;
        for (&nets, std.enums.values(Places)) |*net, way| net.* = try .init(arena.allocator(), random, way);
        for (0..21) |turns| {
            try out.print("\x1b[2J\x1b[Hafter {d} batches\n", .{10 * turns});
            for (&nets) |*net| {
                try out.print("\n{s}\n", .{@tagName(net.places)});
                for ([_]usize{ lengths[0], lengths[2] }) |len| {
                    const right = try net.right(&scratch, random, len);
                    try out.print("  {d} words  ", .{len});
                    for (0..30) |i| try out.writeAll(if (@as(f64, @floatFromInt(i)) < 30 * right) "█" else "·");
                    try out.print(" {d:.0}%\n", .{100 * right});
                }
                for (0..10) |i| _ = try net.batch(&scratch, random, 10 * turns + i, 210);
            }
            try pause(io, out, 60);
        }
        try pause(io, out, 3000);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion learn-mode

test {
    _ = places;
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
