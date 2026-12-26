//! ai: artificial intelligence from the ground up. Step 22: pictures of digits, as numbers.
//! `zig build run` prints numbers. `zig build run -- scan`, `unroll` and `typical` move until you press Ctrl+C.

const std = @import("std");
const digits = @import("digits.zig");
const Pictures = digits.Pictures;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, scan, unroll, typical };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("scan, unroll or typical\n");
    if (mode != .all) try out.writeAll("\x1b[2J");
    var seed: u64 = undefined;
    init.io.random(std.mem.asBytes(&seed)); // the animations are different each time
    var prng: std.Random.DefaultPrng = .init(seed);
    const random = prng.random();
    const done = switch (mode) {
        .all => all(init.io, out),
        .scan => scan(init.io, random, out),
        .unroll => unroll(init.io, random, out),
        .typical => typical(init.io, out),
    };
    done catch |err| switch (err) {
        error.FileNotFound => try out.writeAll(digits.help),
        else => return err,
    };
}

fn all(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const learn = try digits.load(io, arena.allocator(), .learn);
    const judge = try digits.load(io, arena.allocator(), .judge);
    for ([_]Pictures{ learn, judge }) |part| {
        try out.print("{d} pictures, {d} x {d} pixels, {d} numbers in all\n", .{ part.answers.len, part.high, part.wide, part.pixels.len });
    }

    // #region first
    try out.writeAll("\nthe first four:");
    for (learn.answers[0..4]) |answer| try out.print(" {d}", .{answer});
    try out.writeAll("\n");
    try digits.draw(out, learn.wide, &.{ learn.one(0), learn.one(1), learn.one(2), learn.one(3) });
    try out.writeAll("\nrow 7 of the first one:");
    for (learn.one(0)[7 * learn.wide ..][0..learn.wide]) |pixel| try out.print(" {d}", .{pixel});
    // #endregion first

    // #region counts
    var counts: [10]usize = @splat(0);
    for (learn.answers) |answer| counts[answer] += 1;
    try out.writeAll("\n\nhow often each digit is there:\n");
    for (counts, 0..) |count, digit| try out.print("  {d}: {d}\n", .{ digit, count });
    var empty: usize = 0;
    for (learn.pixels) |pixel| empty += @intFromBool(pixel == 0);
    try out.print("empty pixels: {d:.1}%\n", .{100 * @as(f64, @floatFromInt(empty)) / @as(f64, @floatFromInt(learn.pixels.len))});
    // #endregion counts

    // #region nearest
    const averages = try digits.typical(arena.allocator(), learn);
    var right: [10]f64 = @splat(0);
    var there: [10]f64 = @splat(0);
    for (judge.answers, 0..) |answer, i| {
        there[answer] += 1;
        if (digits.nearest(averages, judge.one(i)) == answer) right[answer] += 1;
    }
    var sum: f64 = 0;
    try out.writeAll("\nthe closest average is the right one:\n");
    for (right, there, 0..) |r, t, digit| {
        sum += r;
        try out.print("  {d}: {d:.1}%\n", .{ digit, 100 * r / t });
    }
    try out.print("  all: {d:.2}%\n", .{100 * sum / @as(f64, @floatFromInt(judge.answers.len))});
    // #endregion nearest
}

// #region scan
/// A magnifier moves over a picture and shows the numbers that are really there.
fn scan(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const pictures = try digits.load(io, arena.allocator(), .judge);
    while (true) {
        const i = random.uintLessThan(usize, pictures.answers.len);
        const picture = pictures.one(i);
        var top: usize = 4;
        while (top <= 20) : (top += 4) for (0..21) |left| {
            try out.print("\x1b[Hpicture {d} shows a {d}. Rows {d} to {d}, columns {d} to {d}:\x1b[K\n", .{ i, pictures.answers[i], top, top + 3, left, left + 7 });
            for (top..top + 4) |row| {
                for (picture[row * 28 + left ..][0..8]) |pixel| try out.print("{d:>5}", .{pixel});
                try out.writeAll("\x1b[K\n");
            }
            // Under the magnifier, ink and paper swap their colours.
            for (0..14) |line| {
                for (0..28) |column| {
                    const inside = 2 * line >= top and 2 * line < top + 4 and column >= left and column < left + 8;
                    const both = (@as(usize, picture[2 * line * 28 + column]) + picture[(2 * line + 1) * 28 + column]) / 2;
                    try out.print("\x1b[{d}m{c}", .{ @as(u8, if (inside) 7 else 0), " .:-=+*#%@"[both * 10 / 256] });
                }
                try out.writeAll("\x1b[0m\x1b[K\n");
            }
            try pause(io, out, 120);
        };
    }
}
// #endregion scan

// #region unroll
/// Row after row leaves the picture and joins a single long line, as a network gets it.
fn unroll(io: std.Io, random: std.Random, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const pictures = try digits.load(io, arena.allocator(), .judge);
    while (true) {
        const i = random.uintLessThan(usize, pictures.answers.len);
        for (0..29) |gone| {
            var rest: [784]u8 = undefined;
            @memcpy(&rest, pictures.one(i));
            @memset(rest[0 .. gone * 28], 0);
            try out.print("\x1b[Ha {d}: {d} of 28 rows are in the line, {d} numbers\x1b[K\n", .{ pictures.answers[i], gone, gone * 28 });
            try digits.draw(out, 28, &.{&rest});
            // The line is too long for a terminal, so it's cut into pieces of 98 numbers.
            for (0..8) |piece| {
                for (pictures.one(i)[98 * piece ..][0..98], 98 * piece..) |pixel, at| {
                    try out.writeByte(if (at >= gone * 28) ' ' else if (pixel == 0) '_' else " .:-=+*#%@"[@as(usize, pixel) * 10 / 256]);
                }
                try out.writeAll("\x1b[K\n");
            }
            try pause(io, out, if (gone == 28) 1500 else 150);
        }
    }
}
// #endregion unroll

// #region typical-mode
/// The average of more and more pictures of the same digit.
fn typical(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const pictures = try digits.load(io, arena.allocator(), .judge);
    while (true) for (0..10) |digit| {
        var sums: [784]usize = @splat(0);
        var count: usize = 0;
        for (pictures.answers, 0..) |answer, i| {
            if (answer != digit) continue;
            count += 1;
            for (&sums, pictures.one(i)) |*sum, pixel| sum.* += pixel;
            if (count > 20 and count % 20 != 0) continue; // the first ones slowly, then faster
            var average: [784]u8 = undefined;
            for (&average, sums) |*pixel, sum| pixel.* = @intCast(sum / count);
            try out.print("\x1b[Hleft: the average of {d} pictures of a {d}. Right: the last one\x1b[K\n", .{ count, digit });
            try digits.draw(out, 28, &.{ &average, pictures.one(i) });
            try pause(io, out, if (count <= 20) 200 else 60);
        }
        try pause(io, out, 1000);
    };
}
// #endregion typical-mode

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
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
