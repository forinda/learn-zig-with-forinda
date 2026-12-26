//! ai: artificial intelligence from the ground up. Step 27: text cut into pieces.
//! `zig build run` prints numbers. `zig build run -- join`, `type` and `sizes` move until you press Ctrl+C.
//! `zig build run -- split "some text"` shows the pieces of your own text, and `file my.txt` learns from a file.

const std = @import("std");
const tokens = @import("tokens.zig");
const Tokenizer = tokens.Tokenizer;

const story = @embedFile("story.txt");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, join, type, sizes, split, file };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("join, type, sizes, split \"some text\", or file my.txt\n");
    if ((mode == .split or mode == .file) and args.len < 3) return out.writeAll("which one?  split \"some text\", or file my.txt\n");
    switch (mode) {
        .all => try all(arena, out),
        .join => try join(init.io, out),
        .type => try typed(init.io, arena, out),
        .sizes => try sizes(init.io, arena, out),
        .split => {
            const tokenizer: Tokenizer = try .learn(arena, story, 512);
            const some = try tokenizer.encode(arena, args[2]);
            try show(out, tokenizer, some);
            try out.print("\n{d} bytes, {d} tokens\n", .{ args[2].len, some.len });
        },
        .file => {
            const text = std.Io.Dir.cwd().readFileAlloc(init.io, args[2], arena, .limited(5_000_000)) catch |err|
                return out.print("{s}: {t}\n", .{ args[2], err });
            try table(arena, out, text);
        },
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

// #region show
/// The pieces, one after the other, on two backgrounds in turns. A line break is shown as ⏎.
fn show(out: *std.Io.Writer, tokenizer: Tokenizer, some: []const u16) !void {
    for (some, 0..) |token, i| {
        var buffer: [256]u8 = undefined;
        var piece: std.Io.Writer = .fixed(&buffer);
        tokenizer.decode(&piece, &.{token}) catch {}; // longer than 256 bytes: the start is enough
        try out.writeAll(if (i % 2 == 0) "\x1b[48;5;24;97m" else "\x1b[48;5;130;97m");
        const bytes = piece.buffered();
        // A part of a letter can't be shown on its own.
        if (!std.unicode.utf8ValidateSlice(bytes)) {
            for (bytes) |byte| try out.print("<{x}>", .{byte});
        } else for (bytes) |byte| {
            if (byte == '\n') try out.writeAll("⏎") else try out.writeByte(byte);
        }
    }
    try out.writeAll("\x1b[0m");
}
// #endregion show

// #region table
/// More pieces make the text shorter. But each new one helps less than the one before.
fn table(arena: std.mem.Allocator, out: *std.Io.Writer, text: []const u8) !void {
    try out.print("{d} bytes\n   pieces   tokens   bytes per token\n", .{text.len});
    for ([_]usize{ 256, 300, 400, 512, 1024, 2048 }) |size| {
        const tokenizer: Tokenizer = try .learn(arena, text, size);
        const some = try tokenizer.encode(arena, text);
        try out.print("{d:>9} {d:>8} {d:>17.2}\n", .{ 256 + tokenizer.pairs.len, some.len, @as(f64, @floatFromInt(text.len)) / @as(f64, @floatFromInt(@max(1, some.len))) });
        try out.flush();
        if (256 + tokenizer.pairs.len < size) break; // no pair is left
    }
}
// #endregion table

fn all(arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const tokenizer: Tokenizer = try .learn(arena, story, 512);
    try out.writeAll("the first ten pairs:");
    for (256..266) |number| {
        try out.writeAll(" \"");
        try tokenizer.decode(out, &.{@intCast(number)});
        try out.writeAll("\"");
    }
    try out.writeAll("\nthe longest pieces:\n");
    var long: usize = 0;
    for (256..256 + tokenizer.pairs.len) |number| {
        var buffer: [256]u8 = undefined;
        var piece: std.Io.Writer = .fixed(&buffer);
        try tokenizer.decode(&piece, &.{@intCast(number)});
        if (piece.end < 12) continue;
        try out.print("  {d} \"{f}\"\n", .{ number, std.zig.fmtString(piece.buffered()) });
        long += 1;
        if (long == 8) break;
    }
    for ([_][]const u8{ "Tina rode up the hill.", "The bicycle is steeper than strawberry.", "Zoë 🚲" }) |text| {
        const some = try tokenizer.encode(arena, text);
        try show(out, tokenizer, some);
        try out.print("  {d} bytes, {d} tokens\n ", .{ text.len, some.len });
        for (some) |token| try out.print(" {d}", .{token});
        try out.writeAll("\n");
    }
    try out.writeAll("\nthe story: ");
    try table(arena, out, story);
}

// #region join-mode
/// The start of the story, and one pair after the other grows together.
fn join(io: std.Io, out: *std.Io.Writer) !void {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    while (true) {
        for (0..200) |count| {
            const tokenizer: Tokenizer = try .learn(arena.allocator(), story, 256 + count);
            const some = try tokenizer.encode(arena.allocator(), story);
            const start = try tokenizer.encode(arena.allocator(), story[0..437]);
            try out.print("\x1b[2J\x1b[H{d} pieces, and the whole story is {d} tokens", .{ 256 + count, some.len });
            if (count > 0) {
                try out.writeAll(". The newest: \"");
                var buffer: [256]u8 = undefined;
                var piece: std.Io.Writer = .fixed(&buffer);
                try tokenizer.decode(&piece, &.{@intCast(255 + count)});
                try out.print("{f}\"", .{std.zig.fmtString(piece.buffered())});
            }
            try out.writeAll("\n\n");
            try show(out, tokenizer, start);
            try out.writeAll("\n");
            try pause(io, out, if (count < 12) 900 else 250);
            _ = arena.reset(.retain_capacity);
        }
        try pause(io, out, 3000);
    }
}
// #endregion join-mode

// #region type-mode
/// A sentence types itself. With a new letter, there may be fewer tokens than before.
fn typed(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const tokenizer: Tokenizer = try .learn(arena, story, 512);
    const sentences = [_][]const u8{ "The old rider looked at the big stone.", "The bicycle is steeper than strawberry.", "Zoë rides 🚲 up the hill, 1000 times!" };
    while (true) for (sentences) |sentence| {
        var letters = (try std.unicode.Utf8View.init(sentence)).iterator();
        while (letters.nextCodepointSlice()) |_| {
            const some = try tokenizer.encode(arena, sentence[0..letters.i]);
            try out.print("\x1b[2J\x1b[H{d} bytes, {d} tokens\n\n", .{ letters.i, some.len });
            try show(out, tokenizer, some);
            try out.writeAll("\n\n");
            for (some) |token| try out.print("{d} ", .{token});
            try out.writeAll("\n");
            try pause(io, out, 220);
        }
        try pause(io, out, 2500);
    };
}
// #endregion type-mode

// #region sizes-mode
/// The number of tokens in the story, as bars, while the number of pieces grows.
fn sizes(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const tokenizer: Tokenizer = try .learn(arena, story, 1024);
    while (true) {
        try out.writeAll("\x1b[2J\x1b[Hpieces   tokens in the story\n");
        var count: usize = 0;
        while (count <= tokenizer.pairs.len) : (count += 32) {
            const some = try (Tokenizer{ .pairs = tokenizer.pairs[0..count] }).encode(arena, story);
            try out.print("{d:>6} {d:>6} ", .{ 256 + count, some.len });
            for (0..some.len / 50) |_| try out.writeAll("█");
            try out.writeAll("\n");
            try pause(io, out, 250);
        }
        try pause(io, out, 3000);
    }
}
// #endregion sizes-mode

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
    _ = @import("tokens.zig");
    _ = @import("training.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
