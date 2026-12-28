//! Two million short stories, written for children of three or four. The data comes from a file, so the first job is to
//! look at it, make it plain, and turn it into numbers that the training can read at full speed.

const std = @import("std");
const Allocator = std.mem.Allocator;
const tokens = @import("tokens.zig");

pub const help =
    \\The stories aren't here yet. Get them into the folder "data" next to build.zig (1.9 GB):
    \\
    \\  mkdir data
    \\  cd data
    \\  curl -LO https://huggingface.co/datasets/roneneldan/TinyStories/resolve/main/TinyStories-train.txt
    \\  curl -LO https://huggingface.co/datasets/roneneldan/TinyStories/resolve/main/TinyStories-valid.txt
    \\
    \\Then check that they arrived whole:
    \\
    \\  sha256sum -c <<'END'
    \\  c5cf5e22ff13614e830afbe61a99fbcbe8bcb7dd72252b989fa1117a368d401f  TinyStories-train.txt
    \\  94e431816c4cce81ff71e4408ff8d3bda9a42e8d2663986697c3954288cb38b4  TinyStories-valid.txt
    \\  END
    \\
;

// #region clean
/// A character that isn't plain text, and what it becomes. Everything else that isn't plain text is dropped.
pub const Swap = struct { from: u21, to: []const u8, what: []const u8 };

pub const swaps = [_]Swap{
    .{ .from = '\u{2018}', .to = "'", .what = "left single quote" },
    .{ .from = '\u{2019}', .to = "'", .what = "right single quote" },
    .{ .from = '\u{201C}', .to = "\"", .what = "left double quote" },
    .{ .from = '\u{201D}', .to = "\"", .what = "right double quote" },
    .{ .from = '\u{2013}', .to = "-", .what = "en dash" },
    .{ .from = '\u{2014}', .to = "-", .what = "em dash" },
    .{ .from = '\u{2026}', .to = "...", .what = "three dots" },
    .{ .from = '\u{00A0}', .to = " ", .what = "a space that doesn't break" },
    .{ .from = '\u{200A}', .to = " ", .what = "a hair-thin space" },
};

pub const Counts = struct { swapped: usize = 0, dropped: usize = 0 };

/// Makes a text plain: known characters become their plain twin, and anything else above 127 is dropped. Bytes that
/// aren't proper text are dropped as well, so whatever comes in, what comes out is plain text.
pub fn clean(out: *std.Io.Writer, text: []const u8, counts: *Counts) !void {
    var i: usize = 0;
    while (i < text.len) {
        const length = std.unicode.utf8ByteSequenceLength(text[i]) catch {
            counts.dropped += 1;
            i += 1;
            continue;
        };
        if (i + length > text.len) {
            // A letter's first byte with its rest cut off by the end of the text. Only that byte is bad, so it
            // goes the way every other bad byte goes: counted, stepped over, and the text read on. Stopping here
            // threw away whatever followed it, which on a text ending mid-letter was the whole of the rest.
            counts.dropped += 1;
            i += 1;
            continue;
        }
        const letter = std.unicode.utf8Decode(text[i .. i + length]) catch {
            counts.dropped += 1;
            i += 1;
            continue;
        };
        i += length;
        if (letter < 128) {
            try out.writeByte(@intCast(letter));
            continue;
        }
        for (swaps) |swap| {
            if (swap.from != letter) continue;
            try out.writeAll(swap.to);
            counts.swapped += 1;
            break;
        } else counts.dropped += 1;
    }
}
// #endregion clean

// #region each
pub const mark = "<|endoftext|>";

/// The stories of a file, one after another, without the empty ones and without spaces at their ends.
pub const Each = struct {
    rest: []const u8,

    pub fn next(all: *Each) ?[]const u8 {
        while (all.rest.len != 0) {
            const end = std.mem.indexOf(u8, all.rest, mark) orelse all.rest.len;
            const story = std.mem.trim(u8, all.rest[0..end], " \n\r\t");
            all.rest = all.rest[@min(all.rest.len, end + mark.len)..];
            if (story.len != 0) return story;
        }
        return null;
    }
};

pub fn each(text: []const u8) Each {
    return .{ .rest = text };
}
// #endregion each

// #region file
/// The stories as numbers: two bytes for each piece, in the order of the file. The training reads it as it is.
pub fn save(io: std.Io, name: []const u8, pieces: []const u16) !void {
    var buffer: [64 * 1024]u8 = undefined;
    var file = try std.Io.Dir.cwd().createFile(io, name, .{});
    defer file.close(io);
    var writer = file.writer(io, &buffer);
    for (pieces) |piece| try writer.interface.writeInt(u16, piece, .little);
    try writer.interface.flush();
}

/// And back. The file is read as it stands, so this computer has to count the same way round as the one that wrote it.
pub fn load(io: std.Io, arena: Allocator, name: []const u8) ![]const u16 {
    const bytes = try std.Io.Dir.cwd().readFileAlloc(io, name, std.heap.page_allocator, .limited(4_000_000_000));
    defer std.heap.page_allocator.free(bytes); // finished with once the numbers are read out of it
    if (bytes.len % 2 != 0) return error.WrongLength;
    const pieces = try arena.alloc(u16, bytes.len / 2);
    for (pieces, 0..) |*piece, i| piece.* = std.mem.readInt(u16, bytes[2 * i ..][0..2], .little);
    return pieces;
}

/// The pairs of a tokenizer, so that the numbers in the file can be read again later.
pub fn saveTokenizer(io: std.Io, name: []const u8, tokenizer: tokens.Tokenizer) !void {
    const flat = try std.heap.page_allocator.alloc(u16, 2 * tokenizer.pairs.len);
    defer std.heap.page_allocator.free(flat);
    for (tokenizer.pairs, 0..) |pair, i| flat[2 * i ..][0..2].* = pair;
    try save(io, name, flat);
}

pub fn loadTokenizer(io: std.Io, arena: Allocator, name: []const u8) !tokens.Tokenizer {
    const flat = try load(io, arena, name);
    if (flat.len % 2 != 0) return error.WrongLength;
    const pairs = try arena.alloc(tokens.Pair, flat.len / 2);
    for (pairs, 0..) |*pair, i| pair.* = flat[2 * i ..][0..2].*;
    return .{ .pairs = pairs };
}
// #endregion file

// #region lengths
/// How long the stories are, in bytes: the shortest, the middle one, the longest, and the mean.
pub const Lengths = struct { count: usize, shortest: usize, tenth: usize, middle: usize, ninetieth: usize, longest: usize, mean: usize };

pub fn lengths(arena: Allocator, text: []const u8) !Lengths {
    var all: std.ArrayList(usize) = .empty;
    var sum: usize = 0;
    var stories = each(text);
    while (stories.next()) |story| {
        try all.append(arena, story.len);
        sum += story.len;
    }
    if (all.items.len == 0) return error.NoStories;
    std.mem.sort(usize, all.items, {}, std.sort.asc(usize));
    const n = all.items.len;
    return .{
        .count = n,
        .shortest = all.items[0],
        .tenth = all.items[n / 10],
        .middle = all.items[n / 2],
        .ninetieth = all.items[9 * n / 10],
        .longest = all.items[n - 1],
        .mean = sum / n,
    };
}
// #endregion lengths

// #region test
test "cleaning leaves plain text, whatever comes in" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var counts: Counts = .{};
    try clean(&out.writer, "\u{201C}Hi,\u{201D} said Tom \u{2013} and left\u{2026} \u{1F393}\xff", &counts);
    try std.testing.expectEqualStrings("\"Hi,\" said Tom - and left... ", out.written());
    try std.testing.expectEqual(4, counts.swapped); // two quotes, a dash and the three dots
    try std.testing.expectEqual(2, counts.dropped); // the hat, and the byte that isn't text
    for (out.written()) |byte| try std.testing.expect(byte < 128);
}

test "a letter cut off by the end of the text costs only its own bytes" {
    var counts: Counts = .{};
    var room: [64]u8 = undefined;

    // "\xe2" begins a three-byte letter, so its rest is missing. What follows it is ordinary text and has to
    // survive: the cleaner used to stop at the cut and drop everything after it.
    var into: std.Io.Writer = .fixed(&room);
    try clean(&into, "ok\xe2A", &counts);
    try std.testing.expectEqualStrings("okA", into.buffered());
    try std.testing.expectEqual(@as(usize, 1), counts.dropped);

    // And with nothing after the cut, the byte is still counted rather than passed over in silence.
    var alone: Counts = .{};
    var other: std.Io.Writer = .fixed(&room);
    try clean(&other, "ok\xe2", &alone);
    try std.testing.expectEqualStrings("ok", other.buffered());
    try std.testing.expectEqual(@as(usize, 1), alone.dropped);
}

test "the stories come out one at a time, and the empty ones are left out" {
    var all = each("One." ++ mark ++ "\n\n" ++ mark ++ "  Two.\n" ++ mark);
    try std.testing.expectEqualStrings("One.", all.next().?);
    try std.testing.expectEqualStrings("Two.", all.next().?);
    try std.testing.expectEqual(null, all.next());
    var none = each("");
    try std.testing.expectEqual(null, none.next());
    var one = each("No mark at the end");
    try std.testing.expectEqualStrings("No mark at the end", one.next().?);
}

test "a piece never reaches over a space" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = "hug pug hug bug hug pug";
    var counts: std.StringHashMapUnmanaged(usize) = .empty;
    try tokens.countWords(a, text, &counts);
    // "hug" at the start is another word than " hug" in the middle: a word carries its space.
    try std.testing.expectEqual(4, counts.count());
    try std.testing.expectEqual(1, counts.get("hug").?);
    try std.testing.expectEqual(2, counts.get(" hug").?);

    const quick = try tokens.learnWords(a, counts, 280, null);
    try std.testing.expect(quick.pairs.len > 0);
    for (quick.pairs, 256..) |_, number| {
        var piece: std.Io.Writer.Allocating = .init(a);
        try quick.decode(&piece.writer, &.{@intCast(number)});
        try std.testing.expectEqual(null, std.mem.indexOfScalar(u8, piece.written()[1..], ' '));
    }
    // Learning from the whole text does reach over: here it joins "g" and " ".
    const slow: tokens.Tokenizer = try .learn(a, text, 280);
    var over: usize = 0;
    for (slow.pairs, 256..) |_, number| {
        var piece: std.Io.Writer.Allocating = .init(a);
        try slow.decode(&piece.writer, &.{@intCast(number)});
        over += @intFromBool(std.mem.indexOfScalar(u8, piece.written()[1..], ' ') != null);
    }
    try std.testing.expect(over > 0);
}

test "the cache gives the same pieces, and knows each word once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = "the cat sat on the mat the cat";
    var counts: std.StringHashMapUnmanaged(usize) = .empty;
    try tokens.countWords(a, text, &counts);
    var cache: tokens.Cache = .{ .tokenizer = try tokens.learnWords(a, counts, 300, null) };
    var pieces: std.ArrayList(u16) = .empty;
    try cache.encode(a, text, &pieces);
    try std.testing.expectEqual(6, cache.cut); // "the", " cat", " sat", " on", " the", " mat"
    try std.testing.expectEqual(2, cache.hits);
    try std.testing.expectEqualSlices(u16, try cache.tokenizer.encode(a, text), pieces.items);
    var back: std.Io.Writer.Allocating = .init(a);
    try cache.tokenizer.decode(&back.writer, pieces.items);
    try std.testing.expectEqualStrings(text, back.written());
}
// #endregion test
