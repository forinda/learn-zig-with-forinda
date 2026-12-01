//! Questions to the player: reading answers from the terminal and making sense of them.

const std = @import("std");

const Trie = @import("sim").text.Trie;
const freeField = @import("sim").field.freeField;
const loadField = @import("sim").field.loadField;
const roster_text = @import("sim").field.roster_text;

/// Prints `question`, then reads one line of the answer, without the spaces or `\r` around it.
/// `null` when there's nothing more to read (the input ended); `error.StreamTooLong` when the line
/// doesn't fit in the reader's buffer.
pub fn askLine(in: *std.Io.Reader, out: *std.Io.Writer, question: []const u8) !?[]const u8 {
    try out.print("{s}", .{question});
    try out.flush(); // the question must be on screen before we wait for the answer
    const line = in.takeDelimiter('\n') catch |e| switch (e) {
        error.StreamTooLong => {
            // Throw away the rest of that line, so the next question reads the next line, not its end.
            _ = in.discardDelimiterInclusive('\n') catch 0;
            return e;
        },
        else => return e,
    } orelse {
        try out.print("\n", .{}); // nobody typed Enter, so end the question's line ourselves
        return null;
    };
    return std.mem.trim(u8, line, " \t\r");
}

/// Like `askLine`, but the answer can be any length: it's collected in memory from `gpa`, which grows as
/// needed. The caller owns the answer and frees it with `gpa.free`. `null` when the input has ended.
pub fn askLineAlloc(gpa: std.mem.Allocator, in: *std.Io.Reader, out: *std.Io.Writer, question: []const u8) !?[]u8 {
    try out.print("{s}", .{question});
    try out.flush();
    var line: std.Io.Writer.Allocating = .init(gpa);
    defer line.deinit(); // the growing buffer goes, whatever happens; the answer is a copy
    const n = try in.streamDelimiterEnding(&line.writer, '\n');
    if (in.bufferedLen() > 0) {
        in.toss(1); // the '\n' that ended the line
    } else if (n == 0) {
        try out.print("\n", .{});
        return null; // the input ended before anything was typed
    }
    return try gpa.dupe(u8, std.mem.trim(u8, line.written(), " \t\r"));
}

/// The rider letter in an answer: one letter A to H, either case. Anything else means rider A.
pub fn pickRider(answer: ?[]const u8) u8 {
    const text = answer orelse return 'A';
    if (text.len != 1) return 'A';
    const letter = std.ascii.toUpper(text[0]);
    return if (letter >= 'A' and letter <= 'H') letter else 'A';
}

/// A trie of the roster's names, each standing for its rider's letter.
pub fn riderNames(gpa: std.mem.Allocator) !Trie {
    var trie: Trie = try .init(gpa);
    errdefer trie.deinit(gpa);
    const field = try loadField(gpa, roster_text);
    defer freeField(gpa, field); // the trie copies the letters it needs, not the names
    for (field) |rider| try trie.insert(gpa, rider.full_name, rider.name);
    return trie;
}

/// The rider whose name starts with `typed`, if exactly one does.
pub fn pickRiderByName(names: *const Trie, typed: []const u8) ?u8 {
    var found: [2]u8 = undefined; // room for two: enough to tell "one" from "more than one"
    const matches = names.complete(typed, &found);
    return if (matches.len == 1) matches[0] else null;
}

test "the player picks a rider by letter, either case" {
    try std.testing.expectEqual(@as(u8, 'B'), pickRider("b"));
    try std.testing.expectEqual(@as(u8, 'H'), pickRider("H"));
}

test "anything else, or no answer, makes you rider A" {
    try std.testing.expectEqual(@as(u8, 'A'), pickRider("Z"));
    try std.testing.expectEqual(@as(u8, 'A'), pickRider("bob"));
    try std.testing.expectEqual(@as(u8, 'A'), pickRider(""));
    try std.testing.expectEqual(@as(u8, 'A'), pickRider(null));
}

test "an answer is trimmed of spaces and a Windows \\r" {
    var in: std.Io.Reader = .fixed("  c \r\nnext line\n");
    var buf: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    const answer = try askLine(&in, &out, "Which rider? ");
    try std.testing.expectEqualStrings("c", answer.?);
    try std.testing.expectEqualStrings("Which rider? ", out.buffered());
}

test "after an answer too long, the next question reads the next line" {
    var small: [8]u8 = undefined; // a reader with an 8-byte buffer, like stdin's 64, only smaller
    var reader: std.testing.Reader = .init(&small, &.{.{ .buffer = "far too long an answer\nb\n" }});
    var buf: [128]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    try std.testing.expectError(error.StreamTooLong, askLine(&reader.interface, &out, "? "));
    try std.testing.expectEqualStrings("b", (try askLine(&reader.interface, &out, "? ")).?);
}

test "no input at all is no answer" {
    var in: std.Io.Reader = .fixed("");
    var buf: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    try std.testing.expect(try askLine(&in, &out, "Which rider? ") == null);
}

test "a name of any length comes back whole" {
    var long: [211]u8 = @splat('a'); // 210 letters and a newline: more than any fixed buffer we'd pick
    long[210] = '\n';
    var in: std.Io.Reader = .fixed(&long);
    var buf: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    const name = (try askLineAlloc(std.testing.allocator, &in, &out, "Your name? ")).?;
    defer std.testing.allocator.free(name);
    try std.testing.expectEqual(@as(usize, 210), name.len);
}

test "a name is trimmed, and the last line counts without a newline" {
    var in: std.Io.Reader = .fixed("  Ada Lovelace \r\nGrace");
    var buf: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    const first = (try askLineAlloc(std.testing.allocator, &in, &out, "? ")).?;
    defer std.testing.allocator.free(first);
    const second = (try askLineAlloc(std.testing.allocator, &in, &out, "? ")).?;
    defer std.testing.allocator.free(second);
    try std.testing.expectEqualStrings("Ada Lovelace", first);
    try std.testing.expectEqualStrings("Grace", second);
}

test "no input is no name, and nothing to free" {
    var in: std.Io.Reader = .fixed("");
    var buf: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    try std.testing.expect(try askLineAlloc(std.testing.allocator, &in, &out, "Your name? ") == null);
}

test "the rider question takes a letter or a name" {
    const gpa = std.testing.allocator;
    var names = try riderNames(gpa);
    defer names.deinit(gpa);
    try std.testing.expectEqual(@as(?u8, 'H'), pickRiderByName(&names, "he"));
    try std.testing.expectEqual(@as(?u8, 'E'), pickRiderByName(&names, "Errdefer"));
    try std.testing.expectEqual(@as(?u8, null), pickRiderByName(&names, "Zed"));
}
