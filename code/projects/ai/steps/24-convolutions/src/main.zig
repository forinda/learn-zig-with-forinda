//! ai: artificial intelligence from the ground up. Step 24: small filters that slide over a picture.
//! `zig build run` prints numbers. `zig build run -- slide`, `pool` and `shift` move until you press Ctrl+C.

const std = @import("std");
const digits = @import("digits.zig");
const filters = @import("filters.zig");
const graphs = @import("graph.zig");
const training = @import("training.zig");
const Filters = filters.Filters;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Network = @import("network.zig").Network;
const Optimizer = @import("optimizer.zig").Optimizer;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, slide, pool, shift };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("slide, pool or shift\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    const done = switch (mode) {
        .all => all(init.io, out),
        .slide => slide(init.io, random, out),
        .pool => pool(init.io, random, out),
        .shift => shift(init.io, random, out),
    };
    done catch |err| switch (err) {
        error.FileNotFound => try out.writeAll(digits.help),
        else => return err,
    };
}

/// Five rounds, and then the network goes into a file.
fn study(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, net: anytype, name: []const u8, random: std.Random) !void {
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const learn = try digits.load(io, arena, .learn);
    const others = try digits.load(io, arena, .judge);
    const order = try training.inOrder(arena, learn.answers.len);
    var weights: usize = 0;
    for (net.params) |param| weights += param.values.len;
    try out.print("{d} weights\n round     loss   what it learned   others\n", .{weights});
    var optimizer: Optimizer = try .init(arena, .adam, 0.002, net.params);
    for (1..6) |number| {
        const loss = try training.round(&scratch, net, &optimizer, learn, order, 64, random);
        const known = try training.judge(&scratch, net, learn, 10_000);
        const fresh = try training.judge(&scratch, net, others, 10_000);
        try out.print("{d:>6} {d:>8.4} {d:>16.2}% {d:>7.2}%\n", .{ number, loss, 100 * known, 100 * fresh });
        try out.flush();
    }
    try training.save(io, arena, name, net.params);
    try out.print("kept in {s}\n\n", .{name});
}

fn all(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(24);
    const random = prng.random();
    const others = try digits.load(io, arena.allocator(), .judge);
    const eight: Filters = try .init(arena.allocator(), random, 8);
    const plain: Network = try .init(arena.allocator(), random, &.{ 784, 128, 10 });
    try study(io, arena.allocator(), out, eight, "filters.net", random);
    try study(io, arena.allocator(), out, plain, "plain-101770.net", random);

    // #region moved
    try out.writeAll("all digits moved to the right\npixels   filters     plain\n");
    for ([_]isize{ 0, 1, 2, 3, 4 }) |far| {
        var right: [2]f64 = @splat(0);
        for (0..5000) |i| {
            const picture = filters.moved(others.one(i), far, 0);
            const a = try training.chances(&scratch, eight, &picture);
            const b = try training.chances(&scratch, plain, &picture);
            if (std.mem.findMax(f64, &a) == others.answers[i]) right[0] += 1;
            if (std.mem.findMax(f64, &b) == others.answers[i]) right[1] += 1;
        }
        try out.print("{d:>6} {d:>8.1}% {d:>8.1}%\n", .{ @abs(far), right[0] / 50, right[1] / 50 });
    }
    // #endregion moved
}

/// Filters made by hand, as in Edges.
const kinds = [_]struct { name: []const u8, weights: [10]f64 }{
    .{ .name = "left edges", .weights = .{ -1, 0, 1, -1, 0, 1, -1, 0, 1, 0 } },
    .{ .name = "right edges", .weights = .{ 1, 0, -1, 1, 0, -1, 1, 0, -1, 0 } },
    .{ .name = "upper edges", .weights = .{ -1, -1, -1, 0, 0, 0, 1, 1, 1, 0 } },
    .{ .name = "lower edges", .weights = .{ 1, 1, 1, 0, 0, 0, -1, -1, -1, 0 } },
    .{ .name = "slanted lines", .weights = .{ -1, -1, 2, -1, 2, -1, 2, -1, -1, 0 } },
};

/// What a filter finds in a picture: 26 x 26 numbers, and pooled 13 x 13. As bytes, in the upper left of 28 x 28.
fn find(arena: std.mem.Allocator, picture: []const u8, weights: [10]f64) ![2][784]u8 {
    var graph: Graph = .{ .arena = arena };
    const inputs: Grid = try .fixed(arena, 1, 784);
    for (inputs.values, picture) |*x, pixel| x.* = @floatFromInt(pixel);
    const filter: Grid = try .init(arena, 1, 10);
    @memcpy(filter.values, &weights);
    const large = try graph.relu(try graph.slide(try graph.leaf(inputs), try graph.leaf(filter), Filters.picture, 0));
    const small = try graph.pool(large, .{ .high = 26, .wide = 26 });
    var out: [2][784]u8 = @splat(@splat(0));
    for (&out, [_]graphs.Id{ large, small }, [_]usize{ 26, 13 }) |*bytes, id, side| {
        for (graph.at(id).values, 0..) |v, i| bytes[28 * (i / side) + i % side] = @intFromFloat(@min(255, v / 3));
    }
    return out;
}

// #region slide-mode
/// A filter moves over a digit, and what it finds appears on the right.
fn slide(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const others = try digits.load(io, arena.allocator(), .judge);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) {
        const picture = others.one(random.uintLessThan(usize, others.answers.len));
        for (kinds) |kind| {
            defer _ = scratch.reset(.retain_capacity);
            const found = (try find(scratch.allocator(), picture, kind.weights))[0];
            var place: usize = 0;
            while (place <= 26 * 26) : (place += 13) {
                var left: [784]u8 = undefined;
                @memcpy(&left, picture);
                var right: [784]u8 = @splat(0);
                for (0..place) |i| right[28 * (i / 26) + i % 26] = found[28 * (i / 26) + i % 26];
                if (place < 26 * 26) for (0..9) |spot| {
                    left[28 * (place / 26 + spot / 3) + place % 26 + spot % 3] = 255; // the filter itself
                };
                try out.print("\x1b[Ha filter for {s}\x1b[K\n", .{kind.name});
                try digits.draw(out, 28, &.{ &left, &right });
                try pause(io, out, 50);
            }
            try pause(io, out, 1200);
        }
    }
}
// #endregion slide-mode

// #region pool-mode
/// A digit moves to and fro. In the middle what a filter finds, on the right the same pooled, which changes less.
fn pool(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const others = try digits.load(io, arena.allocator(), .judge);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    while (true) for (kinds) |kind| {
        const picture = others.one(random.uintLessThan(usize, others.answers.len));
        for ([_]isize{ 0, 1, 2, 3, 2, 1, 0, -1, -2, -3, -2, -1 }) |far| {
            defer _ = scratch.reset(.retain_capacity);
            const here = filters.moved(picture, far, 0);
            const found = try find(scratch.allocator(), &here, kind.weights);
            try out.print("\x1b[H{s}, moved by {d:>2}: 26 x 26 numbers, and pooled 13 x 13\x1b[K\n", .{ kind.name, far });
            try digits.draw(out, 28, &.{ &here, &found[0], &found[1] });
            try pause(io, out, 350);
        }
    };
}
// #endregion pool-mode

// #region shift-mode
/// A digit wanders around, and both trained networks say what they see.
fn shift(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const others = try digits.load(io, arena.allocator(), .judge);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const eight: Filters = try .init(arena.allocator(), random, 8);
    const plain: Network = try .init(arena.allocator(), random, &.{ 784, 128, 10 });
    for ([_][]const Grid{ eight.params, plain.params }, [_][]const u8{ "filters.net", "plain-101770.net" }) |params, name| {
        training.load(io, arena.allocator(), name, params) catch |err| switch (err) {
            error.FileNotFound => return out.writeAll("Train them first: zig build run -Doptimize=ReleaseFast\n"),
            else => return err,
        };
    }
    while (true) {
        const i = random.uintLessThan(usize, others.answers.len);
        for (0..40) |turn| {
            const angle = std.math.tau * @as(f64, @floatFromInt(turn)) / 40;
            const right: isize = @intFromFloat(@round(4 * @sin(angle)));
            const down: isize = @intFromFloat(@round(3 * @sin(2 * angle)));
            const picture = filters.moved(others.one(i), right, down);
            try out.print("\x1b[Ha {d}, moved by {d:>2} and {d:>2}\x1b[K\n", .{ others.answers[i], right, down });
            try digits.draw(out, 28, &.{&picture});
            for ([_][10]f64{ try training.chances(&scratch, eight, &picture), try training.chances(&scratch, plain, &picture) }, [_][]const u8{ "filters", "plain  " }) |chances, name| {
                const best = std.mem.findMax(f64, &chances);
                try out.print("{s} {s} {d}, sure by {d:.0}%\x1b[K\n", .{ name, if (best == others.answers[i]) "yes," else "NO, ", best, 100 * chances[best] });
            }
            try pause(io, out, 150);
        }
    }
}
// #endregion shift-mode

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
