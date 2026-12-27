//! English puts adjectives in a fixed order: opinion, size, age, shape, colour, origin, material, purpose.
//! "a lovely little old round green French wooden racing knife" is right, and any other order sounds wrong.
//! Nobody is taught this rule, and almost nobody can say it. So: can a network find it in examples?

const std = @import("std");

// #region words
pub const Kind = enum { opinion, size, age, shape, colour, origin, material, purpose };
pub const kinds = std.enums.values(Kind).len;

/// Four adjectives of each kind, in the order the kinds come in a phrase.
pub const adjectives = [kinds][4][]const u8{
    .{ "lovely", "ugly", "silly", "clever" },
    .{ "big", "little", "tall", "tiny" },
    .{ "old", "young", "new", "ancient" },
    .{ "round", "square", "flat", "thin" },
    .{ "red", "green", "blue", "black" },
    .{ "French", "Dutch", "Greek", "Welsh" },
    .{ "wooden", "metal", "paper", "glass" },
    .{ "racing", "sleeping", "writing", "cooking" },
};

pub const nouns = [_][]const u8{ "knife", "chair", "bird", "hat", "box", "dog", "cup", "bike" };
pub const starts = [_][]const u8{ "the", "that", "this" };

/// Every word the network knows: the edge, the starts, the 32 adjectives, then the nouns.
pub const vocabulary = words: {
    var all: [1 + starts.len + kinds * 4 + nouns.len][]const u8 = undefined;
    all[0] = ".";
    var at = 1;
    for (starts) |word| {
        all[at] = word;
        at += 1;
    }
    for (adjectives) |row| for (row) |word| {
        all[at] = word;
        at += 1;
    };
    for (nouns) |word| {
        all[at] = word;
        at += 1;
    }
    break :words all;
};
pub const edge = 0;
pub const first_adjective = 1 + starts.len;
pub const first_noun = first_adjective + kinds * 4;

/// Which kind an adjective is, or null for a word that isn't one.
pub fn kindOf(word: u8) ?Kind {
    if (word < first_adjective or word >= first_noun) return null;
    return @fromBackingInt(@intCast((word - first_adjective) / 4));
}
// #endregion words

// #region phrase
pub const Phrase = struct {
    words: [7]u8 = @splat(edge),
    len: usize = 0,
    right: bool = true,

    pub fn text(phrase: *const Phrase, out: *std.Io.Writer) !void {
        for (phrase.words[0..phrase.len], 0..) |word, i| try out.print("{s}{s}", .{ if (i == 0) "" else " ", vocabulary[word] });
    }
};

/// A phrase with `many` adjectives, each of a different kind, in the right order: start, adjectives, noun.
pub fn inOrder(random: std.Random, many: usize) Phrase {
    var picked: [kinds]bool = @splat(false);
    for (0..many) |_| {
        while (true) {
            const kind = random.uintLessThan(usize, kinds);
            if (picked[kind]) continue;
            picked[kind] = true;
            break;
        }
    }
    var phrase: Phrase = .{ .len = many + 2 };
    phrase.words[0] = random.uintLessThan(u8, starts.len) + 1;
    var at: usize = 1;
    for (picked, 0..) |taken, kind| {
        if (!taken) continue;
        phrase.words[at] = @intCast(first_adjective + 4 * kind + random.uintLessThan(usize, 4));
        at += 1;
    }
    phrase.words[at] = @intCast(first_noun + random.uintLessThan(usize, nouns.len));
    return phrase;
}

/// The same phrase with two of its adjectives swapped, so the order is wrong.
pub fn swapped(random: std.Random, phrase: Phrase) Phrase {
    var out = phrase;
    const many = phrase.len - 2;
    const a = 1 + random.uintLessThan(usize, many);
    var b = 1 + random.uintLessThan(usize, many);
    while (b == a) b = 1 + random.uintLessThan(usize, many);
    std.mem.swap(u8, &out.words[a], &out.words[b]);
    out.right = false;
    return out;
}

/// Whether the adjectives of a phrase stand in the order English wants.
pub fn allows(phrase: Phrase) bool {
    var last: isize = -1;
    for (phrase.words[1 .. phrase.len - 1]) |word| {
        const kind = kindOf(word) orelse return false;
        if (@backingInt(kind) <= last) return false;
        last = @backingInt(kind);
    }
    return true;
}
// #endregion phrase

// #region held-out
/// Two kinds are never shown together while training: size with colour, and age with material. Whatever the network
/// learns about those two pairs, it has to have learned from the other kinds.
pub const held = [2][2]Kind{ .{ .size, .colour }, .{ .age, .material } };

pub fn heldOut(phrase: Phrase) bool {
    for (held) |pair| {
        var both: usize = 0;
        for (phrase.words[1 .. phrase.len - 1]) |word| {
            const kind = kindOf(word) orelse continue;
            both += @intFromBool(kind == pair[0] or kind == pair[1]);
        }
        if (both == 2) return true;
    }
    return false;
}

/// A phrase of exactly the two kinds of one held-out pair. Nothing in training ever showed these two together, and a
/// table of pairs has nothing at all to go on.
pub fn onlyHeld(random: std.Random, which: usize) Phrase {
    const pair = held[which];
    var phrase: Phrase = .{ .len = 4 };
    phrase.words[0] = random.uintLessThan(u8, starts.len) + 1;
    // @backingInt gives a u3 here, and 4 * 4 doesn't fit in one. The cast has to come first.
    for (pair, 1..) |kind, at| phrase.words[at] = @intCast(first_adjective + 4 * @as(usize, @backingInt(kind)) + random.uintLessThan(usize, 4));
    phrase.words[3] = @intCast(first_noun + random.uintLessThan(usize, nouns.len));
    return phrase;
}

/// A phrase that is (or isn't) held out, right or wrong in turn.
pub fn draw(random: std.Random, held_out: bool, many: usize) Phrase {
    while (true) {
        const phrase = inOrder(random, many);
        const out = if (random.boolean()) phrase else swapped(random, phrase);
        if (heldOut(out) == held_out) return out;
    }
}
// #endregion held-out

// #region table
/// What you get without a network: count which adjective came before which while training, and go with that. It has
/// nothing to say about a pair it never saw.
pub const Table = struct {
    /// counts[a][b]: how often adjective a stood before b in a phrase in the right order.
    counts: [][]usize,

    pub fn init(arena: std.mem.Allocator) !Table {
        const many = kinds * 4;
        const counts = try arena.alloc([]usize, many);
        for (counts) |*row| {
            row.* = try arena.alloc(usize, many);
            @memset(row.*, 0);
        }
        return .{ .counts = counts };
    }

    pub fn learn(table: Table, random: std.Random, many: usize) void {
        for (0..many) |_| {
            const phrase = inOrder(random, 2 + random.uintLessThan(usize, 3));
            if (heldOut(phrase)) continue;
            const words = phrase.words[1 .. phrase.len - 1];
            for (words, 0..) |earlier, i| for (words[i + 1 ..]) |later| {
                table.counts[earlier - first_adjective][later - first_adjective] += 1;
            };
        }
    }

    /// Right when every pair it knows agrees. When it knows none of them, it can only guess.
    pub fn says(table: Table, random: std.Random, phrase: Phrase) bool {
        const words = phrase.words[1 .. phrase.len - 1];
        var known = false;
        for (words, 0..) |earlier, i| for (words[i + 1 ..]) |later| {
            const a = earlier - first_adjective;
            const b = later - first_adjective;
            if (table.counts[a][b] == 0 and table.counts[b][a] == 0) continue;
            known = true;
            if (table.counts[b][a] > table.counts[a][b]) return false;
        };
        return if (known) true else random.boolean();
    }
};
// #endregion table

// #region test
test "the order is right until two adjectives swap" {
    var prng: std.Random.DefaultPrng = .init(36);
    for (0..1000) |_| {
        const phrase = inOrder(prng.random(), 3);
        try std.testing.expect(allows(phrase));
        try std.testing.expect(!allows(swapped(prng.random(), phrase)));
    }
}

test "the held-out pairs never come up while training" {
    var prng: std.Random.DefaultPrng = .init(36);
    for (0..2000) |_| {
        const phrase = draw(prng.random(), false, 3);
        try std.testing.expect(!heldOut(phrase));
    }
    const phrase = draw(prng.random(), true, 2);
    try std.testing.expect(heldOut(phrase));
}

test "a phrase of only the held-out kinds is still in the right order" {
    var prng: std.Random.DefaultPrng = .init(36);
    for (0..200) |i| {
        const phrase = onlyHeld(prng.random(), i % held.len);
        try std.testing.expect(allows(phrase));
        try std.testing.expect(heldOut(phrase));
        // Both adjectives are of the kinds that were asked for, not of some other kind.
        for (phrase.words[1..3], held[i % held.len]) |word, kind| try std.testing.expectEqual(kind, kindOf(word).?);
    }
}

test "the table knows the pairs it saw, and nothing about the others" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(36);
    const random = prng.random();
    const table: Table = try .init(arena.allocator());
    table.learn(random, 4000);
    for (0..100) |_| {
        const phrase = inOrder(random, 3);
        if (heldOut(phrase)) continue;
        try std.testing.expect(table.says(random, phrase));
        try std.testing.expect(!table.says(random, swapped(random, phrase)));
    }
    // Of the held-out pair it knows nothing, in either direction.
    const unseen = onlyHeld(random, 0);
    const a = unseen.words[1] - first_adjective;
    const b = unseen.words[2] - first_adjective;
    try std.testing.expectEqual(0, table.counts[a][b]);
    try std.testing.expectEqual(0, table.counts[b][a]);
}
// #endregion test
