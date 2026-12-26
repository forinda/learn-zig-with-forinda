//! ai: artificial intelligence from the ground up. Step 30: one attention head, that looks back at every word.
//! `zig build run` prints numbers. `zig build run -- ask`, `look`, `sharp` and `learn` move until you press Ctrl+C.

const std = @import("std");
const attention = @import("attention.zig");
const graphs = @import("graph.zig");
const recall = @import("recall.zig");
const Finder = attention.Finder;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, ask, look, sharp, learn };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("ask, look, sharp or learn\n");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    switch (mode) {
        .all => try all(out),
        .ask => try ask(init.io, out),
        .look => try look(init.io, random, out),
        .sharp => try sharp(init.io, random, out),
        .learn => try learn(init.io, random, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region all
fn all(out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    try out.writeAll("steps back   slope that arrives   networks that learn it   batches\n");
    for ([_]usize{ 5, 20, 100 }) |distance| {
        var learned: usize = 0;
        var batches: usize = 0;
        var arrived: f64 = 0;
        for (0..10) |seed| {
            var prng: std.Random.DefaultPrng = .init(30 + seed);
            const random = prng.random();
            var finder: Finder = try .init(arena.allocator(), random);
            const text = try arena.allocator().alloc(u8, distance + 1);
            recall.fill(random, text);
            arrived += @log10(try attention.arrives(&scratch, &finder, text)) / 10;
            batches += try finder.learn(&scratch, random, distance, 1000) orelse 1000;
            learned += @intFromBool(try finder.right(&scratch, random, distance) >= 190);
        }
        try out.print("{d:>10} {d:>20.4} {d:>15} of 10 {d:>17}\n", .{ distance, std.math.pow(f64, 10, arrived), learned, batches / 10 });
        try out.flush();
    }
}
// #endregion all

/// Shares that add up to 1.
fn shares(scores: []const f64, out: []f64) void {
    for (out, 0..) |*share, i| share.* = graphs.share(scores, i);
}

fn bar(out: *std.Io.Writer, value: f64, long: f64) !void {
    for (0..@round(value * long)) |_| try out.writeAll("█");
}

// #region ask-mode
/// Five labels are arrows, and the question is an arrow that turns around.
fn ask(io: std.Io, out: *std.Io.Writer) !void {
    const labels = [_]struct { []const u8, f64 }{ .{ "rider", 0 }, .{ "road", 72 }, .{ "climb", 144 }, .{ "race", 216 }, .{ "team", 288 } };
    var degrees: usize = 0;
    while (true) : (degrees = (degrees + 4) % 360) {
        try out.print("\x1b[2J\x1b[Hthe question points to {d}°\n\n", .{degrees});
        var fits: [5]f64 = undefined;
        for (&fits, labels) |*fit, label| fit.* = 3 * @cos((@as(f64, @floatFromInt(degrees)) - label[1]) * std.math.pi / 180.0);
        var parts: [5]f64 = undefined;
        shares(&fits, &parts);
        for (labels, fits, parts) |label, fit, part| {
            const sign: []const u8 = if (fit < 0) "-" else " ";
            try out.print("{s:<6} at {d:>3}°   fits {s}{d:.2}   {d:>3.0}% ", .{ label[0], label[1], sign, @abs(fit), 100 * part });
            try bar(out, part, 40);
            try out.writeAll("\n");
        }
        try pause(io, out, 120);
    }
}
// #endregion ask-mode

// #region look-mode
/// A trained head reads a text. For each word, you see how much it takes from those before it.
fn look(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var finder: Finder = try .init(arena.allocator(), random);
    _ = try finder.learn(&scratch, random, 12, 1000);
    const names = [_][]const u8{ "red", "blue", "green", "gold", "hm", "so", "well", "oh", "which?" };
    while (true) {
        var text: [13]u8 = undefined;
        recall.fill(random, &text);
        var graph: graphs.Graph = .{ .arena = scratch.allocator() };
        const seen = try finder.read(&graph, &text);
        const parts = graph.at(seen.seen.shares);
        for (0..text.len) |now| {
            try out.writeAll("\x1b[2J\x1b[H");
            for (text[0 .. now + 1], 0..) |word, before| {
                const part = parts.values[now * text.len + before];
                try out.print("{s:<7} {d:>3.0}% ", .{ names[word], 100 * part });
                try bar(out, part, 40);
                try out.writeAll(if (before == now) " <- looks back\n" else "\n");
            }
            if (now == text.len - 1) {
                const scores = graph.at(seen.scores).values[now * Finder.vocabulary ..][0..Finder.vocabulary];
                try out.print("\nit says: {s}\n", .{names[std.mem.findMax(f64, scores)]});
            }
            try pause(io, out, 350);
        }
        try pause(io, out, 1800);
        _ = scratch.reset(.retain_capacity);
    }
}
// #endregion look-mode

// #region sharp-mode
/// Random questions and labels get longer. Without the root, one label soon takes everything.
fn sharp(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    while (true) for (0..9) |power| {
        const size = @as(usize, 1) << @intCast(power);
        var fits: [6]f64 = @splat(0);
        for (0..size) |_| {
            const question = random.floatNorm(f64);
            for (&fits) |*fit| fit.* += question * random.floatNorm(f64);
        }
        var plain: [6]f64 = undefined;
        shares(&fits, &plain);
        for (&fits) |*fit| fit.* /= @sqrt(@as(f64, @floatFromInt(size)));
        var divided: [6]f64 = undefined;
        shares(&fits, &divided);
        try out.print("\x1b[2J\x1b[Harrows of {d} numbers\n", .{size});
        for ([_]*const [6]f64{ &plain, &divided }, [_][]const u8{ "as they are", "divided by the root" }) |parts, name| {
            try out.print("\n{s}\n", .{name});
            for (parts) |part| {
                try out.print("{d:>3.0}% ", .{100 * part});
                try bar(out, part, 40);
                try out.writeAll("\n");
            }
        }
        try pause(io, out, 1100);
    };
}
// #endregion sharp-mode

// #region learn-mode
/// The race from the last step again: 5, 20 and 100 steps back.
fn learn(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const distances = [_]usize{ 5, 20, 100 };
    while (true) {
        var three: [3]Finder = undefined;
        for (&three) |*one| one.* = try .init(arena.allocator(), random);
        for (0..30) |turn| {
            try out.print("\x1b[2J\x1b[Hafter {d} batches\n\nsteps back   right answers\n", .{5 * turn});
            for (&three, distances) |*one, distance| {
                const right = try one.right(&scratch, random, distance);
                try out.print("{d:>10}   ", .{distance});
                for (0..40) |i| try out.writeAll(if (5 * i < right) "█" else "·");
                try out.print(" {d}%\n", .{right / 2});
                for (0..5) |_| _ = try one.batch(&scratch, random, distance);
            }
            try out.writeAll("             ^ guessing gets 25%\n");
            try pause(io, out, 60);
        }
        try pause(io, out, 2500);
        _ = arena.reset(.retain_capacity);
    }
}
// #endregion learn-mode

test {
    _ = attention;
    _ = @import("memory.zig");
    _ = recall;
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
