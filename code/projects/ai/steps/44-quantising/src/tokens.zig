//! Cuts text into pieces that come up often. It finds the pieces by itself: it starts with single bytes, and joins the commonest
//! pair, again and again.

const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Pair = [2]u16;

// #region tokenizer
pub const Tokenizer = struct {
    /// The numbers 0 to 255 are single bytes. Number 256 is the first pair here joined, 257 the second one, and so on.
    pairs: []const Pair,

    /// Learns from a text until there are `size` pieces, or until no pair comes up twice any more.
    pub fn learn(arena: Allocator, text: []const u8, size: usize) !Tokenizer {
        std.debug.assert(size <= 65536); // a u16 can't count further
        var pairs: std.ArrayList(Pair) = .empty;
        var tokens = try bytesOf(arena, text);
        while (256 + pairs.items.len < size) {
            const best = try commonest(arena, tokens) orelse break;
            tokens = join(tokens, best.pair, @intCast(256 + pairs.items.len));
            try pairs.append(arena, best.pair);
        }
        return .{ .pairs = pairs.items };
    }

    /// The text as numbers. It joins the same pairs in the same order as when it learned.
    pub fn encode(tokenizer: Tokenizer, arena: Allocator, text: []const u8) ![]u16 {
        var tokens = try bytesOf(arena, text);
        for (tokenizer.pairs, 256..) |pair, number| tokens = join(tokens, pair, @intCast(number));
        return tokens;
    }

    /// And back again. A piece is one byte, or two smaller pieces.
    pub fn decode(tokenizer: Tokenizer, out: *std.Io.Writer, tokens: []const u16) std.Io.Writer.Error!void {
        for (tokens) |token| {
            if (token < 256) try out.writeByte(@intCast(token)) else try tokenizer.decode(out, &tokenizer.pairs[token - 256]);
        }
    }
};
// #endregion tokenizer

fn bytesOf(arena: Allocator, text: []const u8) ![]u16 {
    const tokens = try arena.alloc(u16, text.len);
    for (tokens, text) |*token, byte| token.* = byte;
    return tokens;
}

// #region join
/// Every place where the two stand next to each other becomes a single number. It works in place, since the result is never longer.
pub fn join(tokens: []u16, pair: Pair, number: u16) []u16 {
    var from: usize = 0;
    var to: usize = 0;
    while (from < tokens.len) : (to += 1) {
        if (from + 1 < tokens.len and tokens[from] == pair[0] and tokens[from + 1] == pair[1]) {
            tokens[to] = number;
            from += 2;
        } else {
            tokens[to] = tokens[from];
            from += 1;
        }
    }
    return tokens[0..to];
}
// #endregion join

// #region commonest
pub const Best = struct { pair: Pair, count: usize };

/// The pair that comes up most often, but at least twice. If two are equally common, it's the one with the smaller numbers, so that
/// the same text always gives the same pieces.
pub fn commonest(arena: Allocator, tokens: []const u16) !?Best {
    var counts: std.AutoHashMapUnmanaged(Pair, usize) = .empty;
    defer counts.deinit(arena);
    for (0..tokens.len -| 1) |i| {
        const entry = try counts.getOrPutValue(arena, tokens[i..][0..2].*, 0);
        entry.value_ptr.* += 1;
    }
    return pick(counts);
}
// #endregion commonest

// #region words
/// A word and how often it comes up. Learning only looks at these, not at the whole text.
pub const Word = struct { pieces: []u16, count: usize };

/// Every word with its count. A word begins at its space, so " the" and "the" are the same piece wherever it stands.
pub fn countWords(arena: Allocator, text: []const u8, counts: *std.StringHashMapUnmanaged(usize)) !void {
    var from: usize = 0;
    for (0..text.len + 1) |i| {
        if (i != text.len and (i == 0 or !starts(text, i))) continue;
        if (i > from) {
            const entry = try counts.getOrPutValue(arena, text[from..i], 0);
            entry.value_ptr.* += 1;
        }
        from = i;
    }
}

/// A new word starts at each space and at each line break.
fn starts(text: []const u8, i: usize) bool {
    return text[i] == ' ' or text[i] == '\n';
}
// #endregion words

// #region learn-words
/// Learns from counted words instead of the whole text. A pair inside a word that comes up a million times is counted a
/// million times, so the result is nearly the same, and it costs as much as the different words, not as much as the text.
pub fn learnWords(arena: Allocator, counts: std.StringHashMapUnmanaged(usize), size: usize, watch: ?*const fn (Pair, usize) void) !Tokenizer {
    std.debug.assert(size <= 65536);
    var words: std.ArrayList(Word) = .empty;
    var all = counts.iterator();
    while (all.next()) |entry| {
        const pieces = try arena.alloc(u16, entry.key_ptr.len);
        for (pieces, entry.key_ptr.*) |*piece, byte| piece.* = byte;
        try words.append(arena, .{ .pieces = pieces, .count = entry.value_ptr.* });
    }
    var pairs: std.ArrayList(Pair) = .empty;
    var seen: std.AutoHashMapUnmanaged(Pair, usize) = .empty;
    defer seen.deinit(arena);
    while (256 + pairs.items.len < size) {
        seen.clearRetainingCapacity();
        for (words.items) |word| for (0..word.pieces.len -| 1) |i| {
            const entry = try seen.getOrPutValue(arena, word.pieces[i..][0..2].*, 0);
            entry.value_ptr.* += word.count;
        };
        const best = pick(seen) orelse break;
        const number: u16 = @intCast(256 + pairs.items.len);
        for (words.items) |*word| word.pieces = join(word.pieces, best.pair, number);
        try pairs.append(arena, best.pair);
        if (watch) |tell| tell(best.pair, best.count);
    }
    return .{ .pairs = pairs.items };
}

/// The commonest pair, at least twice, and always the same one when two are equally common.
fn pick(seen: std.AutoHashMapUnmanaged(Pair, usize)) ?Best {
    var best: ?Best = null;
    var all = seen.iterator();
    while (all.next()) |entry| {
        const one: Best = .{ .pair = entry.key_ptr.*, .count = entry.value_ptr.* };
        if (one.count < 2) continue;
        const old = best orelse {
            best = one;
            continue;
        };
        if (one.count > old.count or (one.count == old.count and std.mem.order(u16, &one.pair, &old.pair) == .lt)) best = one;
    }
    return best;
}
// #endregion learn-words

// #region cache
/// Encoding a word is slow, and the same words come again and again. So each one is cut up once and then remembered.
pub const Cache = struct {
    tokenizer: Tokenizer,
    known: std.StringHashMapUnmanaged([]const u16) = .empty,
    /// How many words were cut up, and how many were already known.
    cut: usize = 0,
    hits: usize = 0,

    pub fn encode(cache: *Cache, arena: Allocator, text: []const u8, out: *std.ArrayList(u16)) !void {
        var from: usize = 0;
        for (0..text.len + 1) |i| {
            if (i != text.len and (i == 0 or !starts(text, i))) continue;
            if (i > from) {
                const entry = try cache.known.getOrPut(arena, text[from..i]);
                if (entry.found_existing) {
                    cache.hits += 1;
                } else {
                    cache.cut += 1;
                    entry.value_ptr.* = try cache.tokenizer.encode(arena, text[from..i]);
                }
                try out.appendSlice(arena, entry.value_ptr.*);
            }
            from = i;
        }
    }
};
// #endregion cache

// #region test
test "the first pairs, by hand" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    // "ug" comes up four times, more often than any other pair.
    const tokenizer: Tokenizer = try .learn(arena.allocator(), "hug pug hug bug", 257);
    try std.testing.expectEqualSlices(Pair, &.{.{ 'u', 'g' }}, tokenizer.pairs);
    const tokens = try tokenizer.encode(arena.allocator(), "mug");
    try std.testing.expectEqualSlices(u16, &.{ 'm', 256 }, tokens);
}

test "three equal letters have two pairs, but only one of them can be joined" {
    var tokens = [_]u16{ 'a', 'a', 'a' };
    try std.testing.expectEqualSlices(u16, &.{ 256, 'a' }, join(&tokens, .{ 'a', 'a' }, 256));
}

test "every text comes back as it was, even bytes that aren't text" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const tokenizer: Tokenizer = try .learn(arena.allocator(), @embedFile("story.txt"), 400);
    try std.testing.expectEqual(144, tokenizer.pairs.len);
    var bytes: [500]u8 = undefined;
    var prng: std.Random.DefaultPrng = .init(27);
    prng.random().bytes(&bytes);
    for ([_][]const u8{ @embedFile("story.txt"), "", "x", "Zoë rides a 🚲", &bytes }) |text| {
        const tokens = try tokenizer.encode(arena.allocator(), text);
        try std.testing.expect(tokens.len <= text.len);
        var back: std.Io.Writer.Allocating = .init(arena.allocator());
        try tokenizer.decode(&back.writer, tokens);
        try std.testing.expectEqualSlices(u8, text, back.written());
    }
}

test "it stops when no pair comes up twice" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqual(0, (try Tokenizer.learn(arena.allocator(), "abcdef", 1000)).pairs.len);
    try std.testing.expectEqual(0, (try Tokenizer.learn(arena.allocator(), "", 1000)).pairs.len);
}
// #endregion test
