//! ai: artificial intelligence from the ground up. Step 26: what a network gets wrong, and your own pictures.
//! `zig build run` prints numbers. `zig build run -- mixed`, `cover` and `filters` move until you press Ctrl+C.
//! `zig build run -- look my.ppm` says what is in your own picture.

const std = @import("std");
const crews = @import("crew.zig");
const mistakes = @import("mistakes.zig");
const photos = @import("photos.zig");
const sights = @import("sight.zig");
const training = @import("training.zig");
const Confusion = mistakes.Confusion;
const Crew = crews.Crew;
const Image = @import("own.zig").Image;
const Optimizer = @import("optimizer.zig").Optimizer;
const Sight = sights.Sight;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, mixed, cover, filters, look };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("mixed, cover, filters, or look and the name of a picture\n");
    if (mode == .look and args.len < 3) return out.writeAll("which picture?  zig build run -- look my.ppm\n");
    if (mode != .all and mode != .look) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    const done = switch (mode) {
        .all => all(init.io, out),
        .mixed => mixed(init.io, random, out),
        .cover => cover(init.io, random, out),
        .filters => filters(init.io, out),
        .look => look(init.io, out, args[2]),
    };
    done catch |err| switch (err) {
        error.FileNotFound => try out.writeAll(photos.help),
        else => return err,
    };
}

/// The network from the last step. If there's none, it learns now.
fn trained(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !Sight {
    var prng: std.Random.DefaultPrng = .init(25);
    const random = prng.random();
    const sight: Sight = try .init(arena, random, 8);
    if (training.load(io, arena, "sight.net", sight.params)) return sight else |err| if (err != error.FileNotFound) return err;
    const known = try photos.load(io, arena, .learn);
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const order = try training.inOrder(arena, known.answers.len);
    var optimizer: Optimizer = try .init(arena, .adam, 0.003, sight.params);
    const cores = std.Thread.getCpuCount() catch 1;
    const crew: Crew = try .init(arena, @min(8, std.math.floorPowerOfTwo(usize, @max(1, cores))), sight.params);
    defer crew.deinit();
    for (0..10) |number| {
        try out.print("there's no sight.net yet, so it learns: round {d} of 10\n", .{number + 1});
        try out.flush();
        optimizer.rate = 0.003 * @as(f64, @floatFromInt(10 - number)) / 10;
        _ = try crews.round(crew, &scratch, sight, &optimizer, known, order, 64, random, photos.vary);
    }
    try training.save(io, arena, "sight.net", sight.params);
    return sight;
}

// #region all
fn all(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const sight = try trained(io, arena.allocator(), out);
    const others = try photos.load(io, arena.allocator(), .judge);
    const guesses = try mistakes.ask(arena.allocator(), &scratch, sight, others, others.answers.len);
    var confusion: Confusion = .{};
    for (guesses) |guess| confusion.add(guess.is, guess.said);

    try table(out, confusion);
    try out.writeAll("\n        found   right if it says so\n");
    for (photos.names, 0..) |name, i| try out.print("{s:<6} {d:>5.1}% {d:>8.1}%\n", .{ name, 100 * confusion.recall(i), 100 * confusion.precision(i) });

    const wrong = try mistakes.worst(arena.allocator(), guesses);
    try out.print("\n{d} of {d} are wrong. Mixed up most often:\n", .{ wrong.len, guesses.len });
    for (confusion.pairs()[0..5]) |pair| try out.print("{s:>6} and {s:<6} {d:>4}\n", .{ photos.names[pair.a], photos.names[pair.b], pair.count });
    var sure: [2]usize = @splat(0);
    var right: [2]usize = @splat(0);
    for (guesses) |guess| {
        const which: usize = @intFromBool(guess.sure > 0.9);
        sure[which] += 1;
        if (guess.is == guess.said) right[which] += 1;
    }
    try out.print("\nmore than 90% sure: {d} photos, {d} of them right\nless sure:          {d} photos, {d} of them right\n", .{ sure[1], right[1], sure[0], right[0] });
    try out.writeAll("\nthe worst mistakes:\n");
    for (0..2) |line| {
        const three = wrong[3 * line ..][0..3];
        try photos.draw(out, &.{ others.one(three[0].photo)[0..3072], others.one(three[1].photo)[0..3072], others.one(three[2].photo)[0..3072] });
        for (three) |guess| try out.print("a {s}, but {d:.1}% {s:<18}", .{ photos.names[guess.is], 100 * guess.sure, photos.names[guess.said] });
        try out.writeAll("\n");
    }
}
// #endregion all

fn table(out: *std.Io.Writer, confusion: Confusion) !void {
    try out.writeAll("it is \\ it says");
    for (photos.names) |name| try out.print("{s:>6}", .{name});
    try out.writeAll("\n");
    for (photos.names, confusion.counts) |name, row| {
        try out.print("{s:<15}", .{name});
        for (row) |count| try out.print("{d:>6}", .{count});
        try out.writeAll("\n");
    }
}

// #region mixed-mode
/// One photo after another, and the table fills up.
fn mixed(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const sight = try trained(io, arena.allocator(), out);
    const others = try photos.load(io, arena.allocator(), .judge);
    while (true) {
        var confusion: Confusion = .{};
        var right: usize = 0;
        for (1..2001) |count| {
            const i = random.uintLessThan(usize, others.answers.len);
            const chances = try training.chances(&scratch, sight, others.one(i));
            const said = std.mem.findMax(f64, &chances);
            confusion.add(others.answers[i], said);
            if (said == others.answers[i]) right += 1;
            // Slowly at first, and then only every tenth one.
            if (count > 20 and count % 10 != 0) continue;
            try out.print("\x1b[H{d} photos, {d} right. A {s}, and it says {s}\x1b[K\n", .{ count, right, photos.names[others.answers[i]], photos.names[said] });
            try photos.draw(out, &.{others.one(i)[0..3072]});
            try table(out, confusion);
            try pause(io, out, if (count <= 20) 500 else 60);
        }
        try pause(io, out, 3000);
    }
}
// #endregion mixed-mode

// #region cover-mode
/// A grey square wanders over a photo. On the right, what mattered stays bright.
fn cover(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const sight = try trained(io, arena.allocator(), out);
    const others = try photos.load(io, arena.allocator(), .judge);
    while (true) {
        const i = random.uintLessThan(usize, others.answers.len);
        const photo = others.one(i)[0..3072];
        const chances = try training.chances(&scratch, sight, photo);
        const said = std.mem.findMax(f64, &chances);
        const falls = try mistakes.matters(&scratch, sight, photo, said);
        const most = @max(0.01, falls[std.mem.findMax(f64, &falls)]);
        var map: [3072]u8 = undefined;
        for (&map, photo) |*v, pixel| v.* = pixel / 6;
        for (falls, 0..) |fall, place| {
            const top = place / 7 * 4;
            const left = place % 7 * 4;
            // The middle of the square, 4 x 4 pixels, gets as bright as the chance falls.
            for (0..3) |colour| for (top + 2..top + 6) |row| for (left + 2..left + 6) |column| {
                const k = 1024 * colour + 32 * row + column;
                map[k] = @trunc(@as(f64, @floatFromInt(photo[k])) * (0.17 + 0.83 * @max(0, fall) / most));
            };
            try out.print("\x1b[Ha {s}, and it says {s}: {d:>5.1}%, and now {d:>5.1}%\x1b[K\n", .{ photos.names[others.answers[i]], photos.names[said], 100 * chances[said], 100 * (chances[said] - fall) });
            try photos.draw(out, &.{ &mistakes.covered(photo, top, left), &map });
            try pause(io, out, 90);
        }
        try pause(io, out, 2500);
    }
}
// #endregion cover-mode

// #region filters-mode
/// One filter after another, with the three photos in which it found the most. What it can't see is dark.
fn filters(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const sight = try trained(io, arena.allocator(), out);
    const others = try photos.load(io, arena.allocator(), .judge);
    const favourites = try mistakes.likes(arena.allocator(), &scratch, sight, others, 2000);
    while (true) for (favourites, 0..) |three, i| {
        const stage: usize = if (i < 8) 0 else if (i < 24) 1 else 2;
        var seen: [3][3072]u8 = undefined;
        for (three, &seen) |liked, *photo| {
            photo.* = others.one(liked.photo)[0..3072].*;
            const high = sights.reach(stage, liked.row);
            const wide = sights.reach(stage, liked.column);
            for (photo, 0..) |*v, k| {
                const inside = k % 1024 / 32 >= high[0] and k % 1024 / 32 <= high[1] and k % 32 >= wide[0] and k % 32 <= wide[1];
                if (!inside) v.* /= 4;
            }
        }
        try out.print("\x1b[Hstage {d}, filter {d}: {s}, {s} and {s}\x1b[K\n", .{
            stage + 1,
            i - @as(usize, if (stage == 0) 0 else if (stage == 1) 8 else 24) + 1,
            photos.names[others.answers[three[0].photo]],
            photos.names[others.answers[three[1].photo]],
            photos.names[others.answers[three[2].photo]],
        });
        try photos.draw(out, &.{ &seen[0], &seen[1], &seen[2] });
        try pause(io, out, 1500);
    };
}
// #endregion filters-mode

// #region look
/// Your own picture, and what the network takes it for.
fn look(io: std.Io, out: *std.Io.Writer, path: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer scratch.deinit();
    const bytes = std.Io.Dir.cwd().readFileAlloc(io, path, arena.allocator(), .limited(500_000_000)) catch |err|
        return out.print("{s}: {t}\n", .{ path, err });
    const image = Image.read(bytes) catch
        return out.print("{s} isn't a PPM file. This makes one:  magick photo.jpg my.ppm\n", .{path});
    const sight = try trained(io, arena.allocator(), out);
    const small = image.small();
    try photos.draw(out, &.{&small});
    const chances = try training.chances(&scratch, sight, &small);
    var order: [10]usize = .{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 };
    std.mem.sort(usize, &order, &chances, struct {
        fn surer(sure: *const [10]f64, a: usize, b: usize) bool {
            return sure[a] > sure[b];
        }
    }.surer);
    for (order[0..3]) |thing| try out.print("{s:<6} {d:>5.1}%\n", .{ photos.names[thing], 100 * chances[thing] });
}
// #endregion look

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

test {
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
    _ = @import("training.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
