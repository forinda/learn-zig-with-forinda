//! ai: artificial intelligence from the ground up. Step 29: why a network with a memory forgets.
//! `zig build run` prints numbers. `zig build run -- fade`, `back`, `cliff` and `recall` move until you press Ctrl+C.

const std = @import("std");
const recalls = @import("recall.zig");
const memories = @import("memory.zig");
const Recall = recalls.Recall;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, fade, back, cliff, recall };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("fade, back, cliff or recall\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .fade => try fade(init.io, out),
        .back => try back(init.io, random, out),
        .cliff => try cliff(init.io, out),
        .recall => try recall(init.io, random, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region all
const Score = struct { learned: usize, first: f64 };

/// Ten new networks: how many learn it, and how long is the slope at the first word before they begin, typically?
fn ten(options: recalls.Options) !Score {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var score: Score = .{ .learned = 0, .first = 0 };
    for (0..10) |seed| {
        var prng: std.Random.DefaultPrng = .init(29 + seed);
        const random = prng.random();
        var one: Recall = try .init(arena.allocator(), random, options);
        const text = one.texts[0];
        recalls.fill(random, text);
        const slopes = try memories.influence(arena.allocator(), one.net, text, text[0]);
        score.first += @log10(slopes[0] / slopes[slopes.len - 1]) / 10;
        _ = try one.learn(&scratch, random, 1000);
        score.learned += @intFromBool(try one.right(arena.allocator(), random) >= 950);
    }
    score.first = std.math.pow(f64, 10, score.first);
    return score;
}

fn all(out: *std.Io.Writer) !void {
    try out.writeAll("a slope, multiplied again and again\n  weight   20 times    100 times\n");
    for ([_]f64{ 0.5, 0.9, 1, 1.1, 1.5 }) |w| try out.print("{d:>8} {e:>10.1} {e:>12.1}\n", .{ w, recalls.single(w, 20), recalls.single(w, 100) });

    try out.writeAll("\nsteps back   slope that arrives   networks that learn it\n");
    for ([_]usize{ 5, 10, 20, 50, 100 }) |distance| {
        const score = try ten(.{ .distance = distance });
        try out.print("{d:>10} {e:>20.1} {d:>15} of 10\n", .{ distance, score.first, score.learned });
        try out.flush();
    }

    try out.writeAll("\nplain steps, large weights, 10 steps back\n");
    for ([_]f64{ std.math.inf(f64), 1 }) |limit| {
        const score = try ten(.{ .distance = 10, .kind = .plain, .rate = 0.3, .gain = 1.5, .limit = limit });
        try out.print("{s:<17} {d} of 10 learn it\n", .{ if (limit == 1) "with clipping" else "without clipping", score.learned });
        try out.flush();
    }
}
// #endregion all

// #region fade-mode
/// The slope goes back through 20 steps, with a different weight each time around.
fn fade(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 0.5, 0.8, 0.95, 1, 1.05, 1.15 }) |weight| {
        try out.print("\x1b[2J\x1b[Heach step back: times {d}\n\n", .{weight});
        for (0..21) |step| {
            const slope = recalls.single(weight, step);
            try out.print("{d:>3} ", .{step});
            for (0..@min(60, @as(usize, @round(10 * slope)))) |_| try out.writeAll("█");
            try out.print(" {d:.4}\n", .{slope});
            try pause(io, out, 90);
        }
        try pause(io, out, 1500);
    };
}
// #endregion fade-mode

// #region back-mode
/// New networks with small, normal and large weights. Two squares more on a bar are ten times as much.
fn back(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) for ([_]f64{ 0.5, 1, 1.5, 3 }) |gain| {
        const one: Recall = try .init(arena.allocator(), random, .{ .distance = 24, .gain = gain });
        recalls.fill(random, one.texts[0]);
        const slopes = try memories.influence(arena.allocator(), one.net, one.texts[0], one.texts[0][0]);
        try out.print("\x1b[2J\x1b[Ha new network, its own weights times {d}\nsteps back  0.000001           1     1000000\n", .{gain});
        for (0..slopes.len) |step| {
            const size = slopes[slopes.len - 1 - step] / slopes[slopes.len - 1];
            try out.print("{d:>10}  ", .{step});
            const long: usize = @round(std.math.clamp(20 + 2 * @log10(size), 0, 40));
            for (0..long) |_| try out.writeAll("█");
            try out.print(" {e:.1}\n", .{size});
            try pause(io, out, 90);
        }
        try pause(io, out, 1500);
        _ = arena.reset(.retain_capacity);
    };
}
// #endregion back-mode

// #region cliff-mode
/// The same walk downhill twice: with a limit for the slope, and without.
fn cliff(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for ([_]f64{ 5, std.math.inf(f64) }) |limit| {
        var w: f64 = 1.25;
        for (0..26) |step| {
            try out.print("\x1b[2J\x1b[H{s}\n\n", .{if (limit == 5) "the slope is at most 5" else "without a limit"});
            // The valley from the side: each column is a weight from 0.7 to 1.3.
            for (0..12) |row| {
                for (0..61) |col| {
                    const at = 0.7 + 0.01 * @as(f64, @floatFromInt(col));
                    const high = 11 - @min(11, recalls.cliff(at).loss);
                    const own = @abs(at - w) < 0.005;
                    const top: usize = @round(high);
                    try out.writeAll(if (own and row + 1 == @max(1, top)) "\x1b[31m●\x1b[0m" else if (row >= top) "░" else " ");
                }
                try out.writeAll("\n");
            }
            try out.print("\nstep {d}: weight {d:.3}, slope {d:.1}\n", .{ step, w, recalls.cliff(w).slope });
            if (w < 0.7) {
                try out.writeAll("it jumped out of the picture\n");
                break;
            }
            try pause(io, out, 180);
            w = recalls.walk(w, limit);
        }
        try pause(io, out, 2000);
    };
}
// #endregion cliff-mode

// #region recall-mode
/// Three networks learn at the same time: one has to look back 5 steps, one 20, and one 100.
fn recall(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const distances = [_]usize{ 5, 20, 100 };
    while (true) {
        var three: [3]Recall = undefined;
        for (&three, distances) |*one, distance| one.* = try .init(arena.allocator(), random, .{ .distance = distance });
        for (0..60) |turn| {
            try out.print("\x1b[2J\x1b[Hafter {d} batches\n\nsteps back   right answers\n", .{10 * turn});
            for (&three, distances) |*one, distance| {
                const right = try one.right(scratch.allocator(), random);
                try out.print("{d:>10}   ", .{distance});
                for (0..40) |i| try out.writeAll(if (25 * i < right) "█" else "·");
                try out.print(" {d}%\n", .{right / 10});
                for (0..10) |_| _ = try one.batch(&scratch, random);
            }
            try out.writeAll("             ^ guessing gets 25%\n");
            try pause(io, out, 60);
        }
        try pause(io, out, 2500);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion recall-mode

test {
    _ = memories;
    _ = recalls;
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
