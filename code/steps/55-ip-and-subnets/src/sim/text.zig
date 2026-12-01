//! Text: the race feed, searching, word wrap, edit distance and a trie.

const std = @import("std");

/// One line of the race feed: when it happened and what, as text in a fixed buffer.
pub const FeedLine = struct {
    pub const max_len = 48;
    clock_s: u32,
    text_buf: [max_len]u8 = undefined,
    len: usize = 0,

    pub fn text(self: *const FeedLine) []const u8 {
        return self.text_buf[0..self.len];
    }
};

/// How many lines the feed keeps.
pub const feed_size = 6;

/// The race feed: the last few lines, in a ring buffer. When it's full, a new line pushes out the oldest.
pub const Feed = struct {
    lines: std.Deque(FeedLine),

    /// A feed that keeps as many lines as `buf` has room for (no allocation: the ring is `buf`).
    pub fn init(buf: []FeedLine) Feed {
        return .{ .lines = .initBuffer(buf) };
    }

    /// Adds a line, written with `fmt` and `args`; text too long for a line is cut.
    pub fn push(self: *Feed, clock_s: u32, comptime fmt: []const u8, args: anytype) void {
        var line: FeedLine = .{ .clock_s = clock_s };
        var w: std.Io.Writer = .fixed(&line.text_buf);
        w.print(fmt, args) catch {}; // full: keep what fits
        line.len = w.buffered().len;
        if (self.lines.len == self.lines.buffer.len) _ = self.lines.popFront(); // drop the oldest
        self.lines.pushBackAssumeCapacity(line);
    }
};

/// Boyer-Moore-Horspool search: compare the needle at a place; on a mismatch, look at the haystack's byte
/// under the needle's last position and jump as far as that byte allows. A byte that isn't in the needle
/// lets it jump the needle's whole length.
pub const Horspool = struct {
    needle: []const u8,
    skip: [256]usize,

    pub fn init(needle: []const u8) Horspool {
        var h: Horspool = .{ .needle = needle, .skip = @splat(needle.len) };
        if (needle.len > 0) {
            for (needle[0 .. needle.len - 1], 0..) |byte, i| h.skip[byte] = needle.len - 1 - i;
        }
        return h;
    }

    /// Where the needle next appears at or after `start`, or `null`.
    pub fn find(self: *const Horspool, haystack: []const u8, start: usize) ?usize {
        const n = self.needle.len;
        if (n == 0) return null;
        var i = start;
        while (i + n <= haystack.len) {
            if (std.mem.eql(u8, haystack[i..][0..n], self.needle)) return i;
            i += self.skip[haystack[i + n - 1]];
        }
        return null;
    }

    /// How many times the needle appears, without overlaps.
    pub fn count(self: *const Horspool, haystack: []const u8) usize {
        var found: usize = 0;
        var i: usize = 0;
        while (self.find(haystack, i)) |at| {
            found += 1;
            i = at + self.needle.len;
        }
        return found;
    }
};

/// Writes `text` in lines of at most `width` columns, breaking between words (greedy: as many words as
/// fit on each line). A word longer than the width gets a line of its own.
pub fn wrap(w: *std.Io.Writer, text: []const u8, width: usize) !void {
    var column: usize = 0;
    var words = std.mem.tokenizeScalar(u8, text, ' ');
    while (words.next()) |word| {
        if (column > 0 and column + 1 + word.len > width) {
            try w.writeByte('\n');
            column = 0;
        }
        if (column > 0) {
            try w.writeByte(' ');
            column += 1;
        }
        try w.writeAll(word);
        column += word.len;
    }
    if (column > 0) try w.writeByte('\n');
}

/// How many single-letter edits (insert, delete, change) turn `a` into `b`, ignoring case: the
/// Levenshtein distance. Dynamic programming: the distance between the first i letters of `a` and the
/// first j of `b` comes from three smaller ones, so the table is filled a row at a time, and only the
/// previous row is needed to fill the next.
pub fn editDistance(gpa: std.mem.Allocator, a: []const u8, b: []const u8) !usize {
    const rows = try gpa.alloc(usize, 2 * (b.len + 1));
    defer gpa.free(rows);
    var previous = rows[0 .. b.len + 1];
    var current = rows[b.len + 1 ..];
    for (previous, 0..) |*d, j| d.* = j; // "" to the first j letters of b: j inserts
    for (a, 1..) |letter_a, i| {
        current[0] = i; // the first i letters of a to "": i deletes
        for (b, 1..) |letter_b, j| {
            const change: usize = if (std.ascii.toLower(letter_a) == std.ascii.toLower(letter_b)) 0 else 1;
            current[j] = @min(
                previous[j] + 1, // delete a's letter
                current[j - 1] + 1, // insert b's letter
                previous[j - 1] + change, // keep it, or change it
            );
        }
        std.mem.swap([]usize, &previous, &current);
    }
    return previous[b.len];
}

/// A trie: a tree of prefixes, one node per letter, so every word starting with the same letters shares
/// those nodes. The nodes live in one list and point at each other by index: a node's first child, and
/// its next sibling (the next child of the same parent). Letters are stored in lower case.
pub const Trie = struct {
    nodes: std.ArrayList(Node),

    const Node = struct {
        letter: u8,
        first_child: ?u32 = null,
        next_sibling: ?u32 = null,
        value: ?u8 = null, // set where a word ends: what the word stands for (a rider's letter)
    };

    pub fn init(gpa: std.mem.Allocator) !Trie {
        var trie: Trie = .{ .nodes = .empty };
        try trie.nodes.append(gpa, .{ .letter = 0 }); // the root: the empty prefix
        return trie;
    }

    pub fn deinit(self: *Trie, gpa: std.mem.Allocator) void {
        self.nodes.deinit(gpa);
    }

    /// The child of `node` for `letter`, if there is one.
    pub fn child(self: *const Trie, node: u32, letter: u8) ?u32 {
        var next = self.nodes.items[node].first_child;
        while (next) |i| : (next = self.nodes.items[i].next_sibling) {
            if (self.nodes.items[i].letter == letter) return i;
        }
        return null;
    }

    pub fn insert(self: *Trie, gpa: std.mem.Allocator, word: []const u8, value: u8) !void {
        var node: u32 = 0;
        for (word) |raw| {
            const letter = std.ascii.toLower(raw);
            node = self.child(node, letter) orelse blk: {
                const new: u32 = @intCast(self.nodes.items.len);
                // the new node goes first among its siblings (appending may move the list: index, not pointer)
                try self.nodes.append(gpa, .{ .letter = letter, .next_sibling = self.nodes.items[node].first_child });
                self.nodes.items[node].first_child = new;
                break :blk new;
            };
        }
        self.nodes.items[node].value = value;
    }

    /// The values of every word that starts with `prefix`, written into `found` (as many as fit).
    pub fn complete(self: *const Trie, prefix: []const u8, found: []u8) []u8 {
        var node: u32 = 0;
        for (prefix) |raw| node = self.child(node, std.ascii.toLower(raw)) orelse return found[0..0];
        var n: usize = 0;
        self.collect(node, found, &n);
        return found[0..n];
    }

    /// Every value at or below `node`: a depth-first walk, by recursion.
    pub fn collect(self: *const Trie, node: u32, found: []u8, n: *usize) void {
        if (self.nodes.items[node].value) |value| {
            if (n.* < found.len) {
                found[n.*] = value;
                n.* += 1;
            }
        }
        var next = self.nodes.items[node].first_child;
        while (next) |i| : (next = self.nodes.items[i].next_sibling) self.collect(i, found, n);
    }
};

test "a feed under its size keeps every line, in order" {
    var buf: [3]FeedLine = undefined;
    var feed: Feed = .init(&buf);
    feed.push(1, "{s}", .{"one"});
    feed.push(2, "{s}", .{"two"});
    var lines = feed.lines.iterator();
    try std.testing.expectEqualStrings("one", lines.next().?.text());
    try std.testing.expectEqualStrings("two", lines.next().?.text());
    try std.testing.expect(lines.next() == null);
}

test "a full feed drops the oldest line, and keeps the newest, oldest first" {
    var buf: [3]FeedLine = undefined;
    var feed: Feed = .init(&buf);
    for (1..6) |i| feed.push(@intCast(i), "line {d}", .{i}); // five lines into three places
    try std.testing.expectEqual(@as(usize, 3), feed.lines.len);
    var lines = feed.lines.iterator();
    try std.testing.expectEqualStrings("line 3", lines.next().?.text());
    try std.testing.expectEqualStrings("line 4", lines.next().?.text());
    try std.testing.expectEqualStrings("line 5", lines.next().?.text());
}

test "a line too long for the feed is cut, not overflowed" {
    var buf: [1]FeedLine = undefined;
    var feed: Feed = .init(&buf);
    const long: [100]u8 = @splat('x');
    feed.push(2, "{s}", .{&long});
    var lines = feed.lines.iterator();
    try std.testing.expectEqual(@as(usize, FeedLine.max_len), lines.next().?.text().len);
}

/// The simplest search: try the needle at every place. What the others must agree with.
fn countNaive(haystack: []const u8, needle: []const u8) usize {
    if (needle.len == 0 or needle.len > haystack.len) return 0;
    var found: usize = 0;
    var i: usize = 0;
    while (i + needle.len <= haystack.len) {
        if (std.mem.eql(u8, haystack[i..][0..needle.len], needle)) {
            found += 1;
            i += needle.len; // matches don't overlap
        } else i += 1;
    }
    return found;
}

test "Horspool, std.mem.count and the naive search agree" {
    const text = "Heap takes the lead. Heap leads. Buffer takes the lead. HeapHeap. Hea";
    for ([_][]const u8{ "Heap", "the lead", "H", "Hea", "Errdefer", "lead. Heap", "aa" }) |needle| {
        const horspool: Horspool = .init(needle);
        try std.testing.expectEqual(countNaive(text, needle), horspool.count(text));
        try std.testing.expectEqual(std.mem.count(u8, text, needle), horspool.count(text));
    }
}

test "a needle longer than the text is never found" {
    const horspool: Horspool = .init("Errdefer crosses the line");
    try std.testing.expectEqual(@as(usize, 0), horspool.count("Heap"));
}

test "wrapping never makes a line longer than the width, and keeps every word" {
    const text = "Heap wins Compile Pass in 21:43, 88 m ahead of Buffer, with Alloc third.";
    var buf: [256]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try wrap(&w, text, 20);
    var lines = std.mem.splitScalar(u8, std.mem.trimEnd(u8, w.buffered(), "\n"), '\n');
    var words: usize = 0;
    while (lines.next()) |line| {
        try std.testing.expect(line.len <= 20);
        var it = std.mem.tokenizeScalar(u8, line, ' ');
        while (it.next()) |_| words += 1;
    }
    try std.testing.expectEqual(@as(usize, 14), words);
}

test "a word longer than the width gets a line of its own" {
    var buf: [64]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try wrap(&w, "a commentatorially long word", 8);
    try std.testing.expectEqualStrings("a\ncommentatorially\nlong\nword\n", w.buffered());
}

test "edit distances" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqual(@as(usize, 3), try editDistance(gpa, "kitten", "sitting"));
    try std.testing.expectEqual(@as(usize, 3), try editDistance(gpa, "", "abc"));
    try std.testing.expectEqual(@as(usize, 0), try editDistance(gpa, "climb", "climb"));
    try std.testing.expectEqual(@as(usize, 1), try editDistance(gpa, "clmb", "climb"));
    try std.testing.expectEqual(@as(usize, 2), try editDistance(gpa, "decsent", "descent"));
    try std.testing.expectEqual(@as(usize, 0), try editDistance(gpa, "LINKER loop", "Linker Loop")); // case doesn't count
}

test "a trie finds the words it holds, ignoring case" {
    const gpa = std.testing.allocator;
    var trie: Trie = try .init(gpa);
    defer trie.deinit(gpa);
    try trie.insert(gpa, "Heap", 'H');
    try trie.insert(gpa, "Buffer", 'B');
    var found: [8]u8 = undefined;
    try std.testing.expectEqualSlices(u8, "H", trie.complete("hEaP", &found));
    try std.testing.expectEqualSlices(u8, "B", trie.complete("buffer", &found));
}

test "a prefix completes to one, several, or no words" {
    const gpa = std.testing.allocator;
    var trie: Trie = try .init(gpa);
    defer trie.deinit(gpa);
    try trie.insert(gpa, "Gamma", 'G');
    try trie.insert(gpa, "Garnet", 'R');
    try trie.insert(gpa, "Heap", 'H');
    var found: [8]u8 = undefined;
    try std.testing.expectEqualSlices(u8, "H", trie.complete("He", &found));
    try std.testing.expectEqual(@as(usize, 2), trie.complete("Ga", &found).len);
    try std.testing.expectEqual(@as(usize, 0), trie.complete("Zed", &found).len);
    try std.testing.expectEqual(@as(usize, 3), trie.complete("", &found).len); // every word
}
