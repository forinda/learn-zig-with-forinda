//! ai: artificial intelligence from the ground up. Step 35: two million stories, made plain and turned into numbers.
//! `zig build run` tells you about the data. `zig build run -- prepare` writes the files the next steps read.
//! `clean`, `pieces` and `words` move until you press Ctrl+C.

const std = @import("std");
const stories = @import("stories.zig");
const tokens = @import("tokens.zig");

/// 2,048 pieces: a good trade, as the table on the page shows. It fits in a u16 with room to spare.
const vocabulary = 2048;

pub fn main(init: std.process.Init) !void {
    var buffer: [64 * 1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, prepare, clean, pieces, words };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("prepare, clean, pieces or words\n");
    switch (mode) {
        .clean => return cleanMode(init.io, out),
        .pieces, .words, .all, .prepare => {},
    }

    const valid = read(init.io, arena, "data/TinyStories-valid.txt") catch |err| switch (err) {
        error.FileNotFound => return out.writeAll(stories.help),
        else => return err,
    };
    switch (mode) {
        .words => return wordsMode(init.io, arena, out, valid),
        .pieces => return piecesMode(init.io, arena, out, valid),
        .all => return all(init.io, arena, out, valid),
        .prepare => return prepare(init.io, arena, out, valid),
        .clean => unreachable,
    }
}

fn read(io: std.Io, arena: std.mem.Allocator, name: []const u8) ![]const u8 {
    return std.Io.Dir.cwd().readFileAlloc(io, name, arena, .limited(2_500_000_000));
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

/// Seconds since `start`, for the tables that say how long something took.
fn since(io: std.Io, start: std.Io.Timestamp) f64 {
    return @as(f64, @floatFromInt(start.untilNow(io, .awake).toNanoseconds())) / 1e9;
}

// #region all
/// What's in the file, and what cleaning finds. Only the 19 MB of held-out stories, so it takes a few seconds.
fn all(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, text: []const u8) !void {
    const long = try stories.lengths(arena, text);
    try out.print("{d} MB, {d} stories\nbytes in a story: shortest {d}, a tenth below {d}, middle {d}, a tenth above {d}, longest {d}\n\n", .{
        text.len / 1_000_000, long.count, long.shortest, long.tenth, long.middle, long.ninetieth, long.longest,
    });

    var plain: std.Io.Writer.Allocating = .init(arena);
    var counts: stories.Counts = .{};
    try stories.clean(&plain.writer, text, &counts);
    try out.print("cleaning: {d} characters swapped, {d} dropped, {d} bytes fewer\n\n", .{ counts.swapped, counts.dropped, text.len - plain.written().len });

    var words: std.StringHashMapUnmanaged(usize) = .empty;
    var start: std.Io.Timestamp = .now(io, .awake);
    try tokens.countWords(arena, plain.written(), &words);
    var many: usize = 0;
    var each = words.valueIterator();
    while (each.next()) |count| many += count.*;
    try out.print("{d} words, {d} of them different, counted in {d:.1} s\n\n", .{ many, words.count(), since(io, start) });

    start = .now(io, .awake);
    const tokenizer = try tokens.learnWords(arena, words, vocabulary, null);
    try out.print("{d} pairs learned from the words in {d:.1} s\n", .{ tokenizer.pairs.len, since(io, start) });

    var cache: tokens.Cache = .{ .tokenizer = tokenizer };
    var pieces: std.ArrayList(u16) = .empty;
    start = .now(io, .awake);
    try cache.encode(arena, plain.written(), &pieces);
    const took = since(io, start);
    try out.print("{d} pieces in {d:.1} s ({d:.0} MB a second), {d:.2} bytes a piece\n{d} words cut up, {d} already known\n", .{
        pieces.items.len,                                          took,
        @as(f64, @floatFromInt(plain.written().len)) / took / 1e6, @as(f64, @floatFromInt(plain.written().len)) / @as(f64, @floatFromInt(pieces.items.len)),
        cache.cut,                                                 cache.hits,
    });

    try out.writeAll("\nthe first story, read back from its numbers\n\n");
    var back: std.Io.Writer.Allocating = .init(arena);
    try tokenizer.decode(&back.writer, pieces.items[0..60]);
    try out.print("{s}…\n", .{back.written()});
}
// #endregion all

// #region prepare
/// The real run: both files, cleaned, cut up and written as numbers. It takes about two minutes and 1 GB of disk.
fn prepare(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, valid: []const u8) !void {
    try out.writeAll("reading the training stories (1.9 GB)…\n");
    const train = try read(io, arena, "data/TinyStories-train.txt");

    var plain: std.Io.Writer.Allocating = .init(arena);
    var counts: stories.Counts = .{};
    var start: std.Io.Timestamp = .now(io, .awake);
    try stories.clean(&plain.writer, train, &counts);
    try out.print("cleaned in {d:.0} s: {d} swapped, {d} dropped\n", .{ since(io, start), counts.swapped, counts.dropped });

    var words: std.StringHashMapUnmanaged(usize) = .empty;
    start = .now(io, .awake);
    try tokens.countWords(arena, plain.written(), &words);
    try out.print("{d} different words in {d:.0} s\n", .{ words.count(), since(io, start) });

    start = .now(io, .awake);
    const tokenizer = try tokens.learnWords(arena, words, vocabulary, null);
    try out.print("{d} pairs in {d:.0} s\n", .{ tokenizer.pairs.len, since(io, start) });
    try stories.saveTokenizer(io, "pieces.bin", tokenizer);

    var cache: tokens.Cache = .{ .tokenizer = tokenizer };
    for ([_][]const u8{ "train", "valid" }) |part| {
        const text = if (part[0] == 't') plain.written() else again: {
            var other: std.Io.Writer.Allocating = .init(arena);
            var more: stories.Counts = .{};
            try stories.clean(&other.writer, valid, &more);
            break :again other.written();
        };
        var pieces: std.ArrayList(u16) = .empty;
        try pieces.ensureTotalCapacity(arena, text.len / 3);
        start = .now(io, .awake);
        try cache.encode(arena, text, &pieces);
        const name = try std.fmt.allocPrint(arena, "{s}.bin", .{part});
        try stories.save(io, name, pieces.items);
        try out.print("{s}: {d} pieces in {d:.0} s, {d} MB on disk\n", .{ name, pieces.items.len, since(io, start), pieces.items.len / 500_000 });
    }
    try out.writeAll("\ntrain.bin, valid.bin and pieces.bin are ready for the next step.\n");
}
// #endregion prepare

// #region clean-mode
/// A story with odd characters in it, cleaned one character at a time.
fn cleanMode(io: std.Io, out: *std.Io.Writer) !void {
    const text = "\u{201C}I\u{2019}m ready,\u{201D} said Mia \u{2013} and the dog \u{2014} a big one \u{2014} ran off\u{2026} \u{1F436}";
    while (true) {
        var upto: usize = 0;
        while (upto <= text.len) {
            var buffer: [512]u8 = undefined;
            var plain: std.Io.Writer = .fixed(&buffer);
            var counts: stories.Counts = .{};
            try stories.clean(&plain, text[0..upto], &counts);
            try out.print("\x1b[2J\x1b[Hfrom the file\n  {s}\n\nplain\n  {s}\n\nswapped {d}, dropped {d}\n", .{ text, plain.buffered(), counts.swapped, counts.dropped });
            try pause(io, out, if (upto == text.len) 1500 else 120);
            upto += std.unicode.utf8ByteSequenceLength(text[@min(upto, text.len - 1)]) catch 1;
        }
    }
}
// #endregion clean-mode

// #region words-mode
/// How few words make up most of the text. That's why remembering each word's pieces pays off.
fn wordsMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, text: []const u8) !void {
    var words: std.StringHashMapUnmanaged(usize) = .empty;
    try tokens.countWords(arena, text, &words);
    var all_counts: std.ArrayList(usize) = .empty;
    var many: usize = 0;
    var each = words.valueIterator();
    while (each.next()) |count| {
        try all_counts.append(arena, count.*);
        many += count.*;
    }
    std.mem.sort(usize, all_counts.items, {}, std.sort.desc(usize));
    while (true) {
        var so_far: usize = 0;
        var upto: usize = 0;
        for (all_counts.items, 1..) |count, i| {
            so_far += count;
            if (i != @as(usize, 1) << @intCast(upto)) continue;
            upto += 1;
            const share = @as(f64, @floatFromInt(so_far)) / @as(f64, @floatFromInt(many));
            try out.print("\x1b[2J\x1b[Hthe {d} commonest of {d} words\n\n", .{ i, all_counts.items.len });
            for (0..@round(50 * share)) |_| try out.writeAll("█");
            try out.print(" {d:.1}% of all the words in the stories\n", .{100 * share});
            try pause(io, out, 400);
        }
        try pause(io, out, 2500);
    }
}
// #endregion words-mode

// #region pieces-mode
/// The vocabulary growing: which pair is joined next, and how much a piece holds.
var writer: ?*std.Io.Writer = null;
var sleeper: ?std.Io = null;
var pieces_so_far: usize = 0;

fn piecesMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, text: []const u8) !void {
    var words: std.StringHashMapUnmanaged(usize) = .empty;
    try tokens.countWords(arena, text, &words);
    while (true) {
        writer = out;
        sleeper = io;
        pieces_so_far = 0;
        _ = try tokens.learnWords(arena, words, 600, &show);
        try pause(io, out, 2500);
    }
}

/// Called for each pair as it is learned. It can only print, since learning knows nothing about screens.
fn show(pair: tokens.Pair, count: usize) void {
    const out = writer orelse return;
    const io = sleeper orelse return;
    pieces_so_far += 1;
    tell(out, io, pair, count) catch {};
}

fn tell(out: *std.Io.Writer, io: std.Io, pair: tokens.Pair, count: usize) !void {
    try out.print("\x1b[2J\x1b[Hpiece number {d}\n\n", .{255 + pieces_so_far});
    for (pair) |half| {
        if (half < 256) try out.print("  {c}\n", .{@as(u8, @intCast(half))}) else try out.print("  piece {d}\n", .{half});
    }
    try out.print("\njoined, because the two stand side by side {d} times\n", .{count});
    try pause(io, out, if (pieces_so_far < 30) 400 else 60);
}
// #endregion pieces-mode

test {
    _ = stories;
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
