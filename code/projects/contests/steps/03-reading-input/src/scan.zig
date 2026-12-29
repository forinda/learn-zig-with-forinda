//! Pulling numbers out of a block of bytes, without an allocator and without a format string.
//!
//! Reading input is not usually where an algorithm's time goes, but it is where a correct algorithm sometimes loses
//! anyway: a million numbers read a character at a time through a formatting layer costs more than the work done
//! with them. This reads them from one block of bytes already in memory.

const std = @import("std");

/// A position in a block of bytes, handing back one number at a time.
pub const Scanner = struct {
    bytes: []const u8,
    pos: usize = 0,

    pub fn init(bytes: []const u8) Scanner {
        return .{ .bytes = bytes };
    }

    /// Step over anything that is not part of a number: spaces, tabs, newlines, carriage returns.
    fn skipGaps(self: *Scanner) void {
        while (self.pos < self.bytes.len and !isNumberStart(self.bytes[self.pos])) self.pos += 1;
    }

    fn isNumberStart(c: u8) bool {
        return c == '-' or (c >= '0' and c <= '9');
    }

    // #region next
    /// The next whole number, or null once the bytes run out.
    ///
    /// Wrapping arithmetic is deliberate: a number too large for an i64 is a broken input, and this is not where a
    /// contest solution should spend its time finding that out. Add the check if your input can hold one.
    pub fn next(self: *Scanner) ?i64 {
        self.skipGaps();
        if (self.pos >= self.bytes.len) return null;

        const negative = self.bytes[self.pos] == '-';
        if (negative) self.pos += 1;

        var value: i64 = 0;
        var digits: usize = 0;
        while (self.pos < self.bytes.len) : (self.pos += 1) {
            const c = self.bytes[self.pos];
            if (c < '0' or c > '9') break;
            value = value *% 10 +% @as(i64, c - '0');
            digits += 1;
        }
        // A lone '-' is not a number; without this it would quietly read as zero.
        if (digits == 0) return null;
        return if (negative) -value else value;
    }
    // #endregion next

    /// How many numbers are left, without consuming them. For tests, not for a hot loop.
    pub fn count(self: Scanner) usize {
        var copy = self;
        var n: usize = 0;
        while (copy.next() != null) n += 1;
        return n;
    }
};

test "numbers come back in order, whatever separates them" {
    var s = Scanner.init("1 2\t3\n4\r\n5   6\n");
    for ([_]i64{ 1, 2, 3, 4, 5, 6 }) |want| try std.testing.expectEqual(want, s.next().?);
    try std.testing.expectEqual(@as(?i64, null), s.next());
}

test "the last number is read whether or not a newline follows it" {
    var with = Scanner.init("10 20\n");
    try std.testing.expectEqual(@as(usize, 2), with.count());
    var without = Scanner.init("10 20");
    try std.testing.expectEqual(@as(usize, 2), without.count());
}

test "negative numbers and zero" {
    var s = Scanner.init("-5 0 -0 -2147483648");
    try std.testing.expectEqual(@as(i64, -5), s.next().?);
    try std.testing.expectEqual(@as(i64, 0), s.next().?);
    try std.testing.expectEqual(@as(i64, 0), s.next().?);
    try std.testing.expectEqual(@as(i64, -2147483648), s.next().?);
}

test "empty input, and input with no numbers in it at all" {
    var empty = Scanner.init("");
    try std.testing.expectEqual(@as(?i64, null), empty.next());
    var blank = Scanner.init("   \n\t\r\n  ");
    try std.testing.expectEqual(@as(?i64, null), blank.next());
}

test "a lone minus sign is not a number" {
    // Without the digit count this would read as 0, and a malformed line would become a plausible value.
    var s = Scanner.init("-");
    try std.testing.expectEqual(@as(?i64, null), s.next());
    var trailing = Scanner.init("7 -");
    try std.testing.expectEqual(@as(i64, 7), trailing.next().?);
    try std.testing.expectEqual(@as(?i64, null), trailing.next());
}

test "a scanner reads the same numbers as the standard library's parser" {
    const text = "41 -7 0 1000000 -999\n";
    var s = Scanner.init(text);
    var words = std.mem.tokenizeAny(u8, text, " \n");
    while (words.next()) |w| {
        try std.testing.expectEqual(try std.fmt.parseInt(i64, w, 10), s.next().?);
    }
    try std.testing.expectEqual(@as(?i64, null), s.next());
}
