//! The course file format: comments, a name, distances with units, gradients in percent. A lexer cuts the text into
//! tokens; `readCourseFile` reads those tokens into the plain lines `parseCourse` knows.
//!
//!     # Heap Hill: one long drag
//!     name "Heap Hill"
//!     flat 1 km
//!     climb 3 km 8%
//!     descent 500 m -6%

const std = @import("std");

const editDistance = @import("text.zig").editDistance;

// #region tokens
/// A place in a file: line and column, both counted from 1, the column in characters (not bytes).
pub const Position = struct { line: u32 = 1, column: u32 = 1 };

/// One piece of the text: a word, a number, a quoted string, a `%`, the end of a line, or the end of the file.
pub const Token = struct {
    kind: Kind,
    text: []const u8, // a string's text is without its quotes
    at: Position,

    pub const Kind = enum { word, number, string, percent, newline, end };
};
// #endregion tokens

// #region lexer
/// Cuts text into tokens, one `next()` at a time. A copy of a lexer is a bookmark: copy it, read ahead, and put the
/// copy back to undo the reading.
pub const Lexer = struct {
    text: []const u8,
    pos: usize = 0,
    at: Position = .{}, // where `pos` is; after an error, where the problem is

    pub const Error = error{ UnexpectedCharacter, UnterminatedString };
    const State = enum { start, comment, word, number, string };

    pub fn init(text: []const u8) Lexer {
        return .{ .text = text };
    }

    /// The next token. A labeled switch is the state machine: `continue :state .word` jumps to the `.word` prong.
    pub fn next(lexer: *Lexer) Error!Token {
        var start = lexer.pos;
        var start_at = lexer.at;
        state: switch (State.start) {
            .start => {
                start = lexer.pos;
                start_at = lexer.at;
                if (lexer.pos == lexer.text.len) return lexer.token(.end, start, start_at);
                switch (lexer.text[lexer.pos]) {
                    ' ', '\t', '\r' => {
                        lexer.advance();
                        continue :state .start;
                    },
                    '#' => continue :state .comment,
                    '"' => {
                        lexer.advance();
                        continue :state .string;
                    },
                    'a'...'z', 'A'...'Z' => continue :state .word,
                    '0'...'9', '-' => {
                        lexer.advance();
                        continue :state .number;
                    },
                    '\n', '%' => |c| {
                        lexer.advance();
                        return lexer.token(if (c == '%') .percent else .newline, start, start_at);
                    },
                    else => return error.UnexpectedCharacter,
                }
            },
            .comment => {
                while (lexer.pos < lexer.text.len and lexer.text[lexer.pos] != '\n') lexer.advance();
                continue :state .start;
            },
            .word => {
                while (lexer.pos < lexer.text.len and std.ascii.isAlphabetic(lexer.text[lexer.pos])) lexer.advance();
                return lexer.token(.word, start, start_at);
            },
            .number => {
                while (lexer.pos < lexer.text.len and (std.ascii.isDigit(lexer.text[lexer.pos]) or lexer.text[lexer.pos] == '.')) lexer.advance();
                return lexer.token(.number, start, start_at);
            },
            .string => {
                if (lexer.pos == lexer.text.len or lexer.text[lexer.pos] == '\n') {
                    lexer.at = start_at; // point at the opening quote, not the end of the line
                    return error.UnterminatedString;
                }
                lexer.advance();
                if (lexer.text[lexer.pos - 1] != '"') continue :state .string;
                return .{ .kind = .string, .text = lexer.text[start + 1 .. lexer.pos - 1], .at = start_at };
            },
        }
    }

    fn token(lexer: *const Lexer, kind: Token.Kind, start: usize, at: Position) Token {
        return .{ .kind = kind, .text = lexer.text[start..lexer.pos], .at = at };
    }

    /// One byte on. A character outside ASCII is several bytes in UTF-8, and every byte after its first looks like
    /// 10xxxxxx: those don't move the column.
    fn advance(lexer: *Lexer) void {
        const c = lexer.text[lexer.pos];
        lexer.pos += 1;
        if (c == '\n') {
            lexer.at = .{ .line = lexer.at.line + 1 };
        } else if (c & 0b1100_0000 != 0b1000_0000) lexer.at.column += 1;
    }
};
// #endregion lexer

// #region read
/// A course file, read: its name (if it gave one) and its road as the plain lines `parseCourse` reads.
pub const CourseFile = struct { name: ?[]const u8, text: []const u8 };

/// What went wrong, and where: filled in when `readCourseFile` returns an error.
pub const Problem = struct { at: Position, found: []const u8 = "", suggestion: ?[]const u8 = null };

pub const max_name_chars = 24;
pub const ReadError = Lexer.Error || error{ UnknownTerrain, ExpectedNumber, ExpectedName, NameTooLong, UnexpectedToken, EmptyCourse, OutOfMemory };

const terrains = [_][]const u8{ "flat", "climb", "descent" };

/// Reads `text`, a course file, into a `CourseFile` allocated from `arena`. On an error, `problem` says where.
pub fn readCourseFile(arena: std.mem.Allocator, text: []const u8, problem: *Problem) ReadError!CourseFile {
    var reader: Reader = .{ .lexer = .init(text), .problem = problem };
    var lines: std.Io.Writer.Allocating = .init(arena);
    var name: ?[]const u8 = null;
    while (true) {
        const first = try reader.next();
        switch (first.kind) {
            .end => break,
            .newline => continue,
            .word => {},
            else => return reader.fail(first, error.UnexpectedToken),
        }
        if (std.mem.eql(u8, first.text, "name")) {
            const quoted = try reader.next();
            if (quoted.kind != .string) return reader.fail(quoted, error.ExpectedName);
            const chars = std.unicode.utf8CountCodepoints(quoted.text) catch return reader.fail(quoted, error.UnexpectedCharacter);
            if (chars > max_name_chars) return reader.fail(quoted, error.NameTooLong);
            name = quoted.text;
        } else if (isTerrain(first.text)) {
            const metres = try reader.distance();
            if (std.mem.eql(u8, first.text, "flat")) {
                lines.writer.print("flat {d}\n", .{metres}) catch return error.OutOfMemory;
            } else {
                const gradient = try reader.expect(.number, error.ExpectedNumber);
                _ = reader.optional(.percent); // `6%` and `6` both mean 6 percent
                lines.writer.print("{s} {d} {s}\n", .{ first.text, metres, gradient.text }) catch return error.OutOfMemory;
            }
        } else {
            problem.suggestion = try closestTerrain(arena, first.text);
            return reader.fail(first, error.UnknownTerrain);
        }
        const after = try reader.next(); // a line holds one thing
        if (after.kind != .newline and after.kind != .end) return reader.fail(after, error.UnexpectedToken);
        if (after.kind == .end) break;
    }
    if (lines.written().len == 0) { // only comments, or only a name: a race of 0 km
        problem.* = .{ .at = reader.lexer.at };
        return error.EmptyCourse;
    }
    return .{ .name = name, .text = lines.written() };
}

fn isTerrain(word: []const u8) bool {
    for (terrains) |terrain| if (std.mem.eql(u8, word, terrain)) return true;
    return false;
}

/// The terrain word within 2 edits of `word`, if there is one.
fn closestTerrain(arena: std.mem.Allocator, word: []const u8) !?[]const u8 {
    for (terrains) |terrain| if (try editDistance(arena, word, terrain) <= 2) return terrain;
    return null;
}

/// The lexer, with the problem to fill in when something's wrong.
const Reader = struct {
    lexer: Lexer,
    problem: *Problem,

    fn next(reader: *Reader) ReadError!Token {
        return reader.lexer.next() catch |e| {
            reader.problem.* = .{ .at = reader.lexer.at };
            return e;
        };
    }

    fn fail(reader: *Reader, token: Token, e: ReadError) ReadError {
        reader.problem.at = token.at;
        reader.problem.found = token.text;
        if (e != error.UnknownTerrain) reader.problem.suggestion = null;
        return e;
    }

    fn expect(reader: *Reader, kind: Token.Kind, e: ReadError) ReadError!Token {
        const token = try reader.next();
        return if (token.kind == kind) token else reader.fail(token, e);
    }

    /// The next token if it's a `kind`; otherwise nothing is read (the lexer goes back to its bookmark).
    fn optional(reader: *Reader, kind: Token.Kind) ?Token {
        const bookmark = reader.lexer;
        const token = reader.lexer.next() catch null;
        if (token != null and token.?.kind == kind) return token;
        reader.lexer = bookmark;
        return null;
    }

    /// A distance in metres: a number, then `km`, `m` or nothing (metres).
    fn distance(reader: *Reader) ReadError!f64 {
        const number = try reader.expect(.number, error.ExpectedNumber);
        const value = std.fmt.parseFloat(f64, number.text) catch return reader.fail(number, error.ExpectedNumber);
        const unit = reader.optional(.word) orelse return value;
        if (std.mem.eql(u8, unit.text, "km")) return value * 1000;
        if (std.mem.eql(u8, unit.text, "m")) return value;
        return reader.fail(unit, error.UnexpectedToken);
    }
};
// #endregion read

// #region tests
fn expectTokens(text: []const u8, kinds: []const Token.Kind) !void {
    var lexer: Lexer = .init(text);
    for (kinds) |kind| try std.testing.expectEqual(kind, (try lexer.next()).kind);
}

test "the lexer cuts a line into tokens and skips comments" {
    try expectTokens("climb 3 km 8% # the steep one\n", &.{ .word, .number, .word, .number, .percent, .newline, .end });
    try expectTokens("name \"Heap Hill\"", &.{ .word, .string, .end });
}

test "a token knows its text and where it starts" {
    var lexer: Lexer = .init("# notes\n  descent -6%");
    _ = try lexer.next(); // the newline after the comment
    const word = try lexer.next();
    try std.testing.expectEqualStrings("descent", word.text);
    try std.testing.expectEqual(Position{ .line = 2, .column = 3 }, word.at);
    try std.testing.expectEqualStrings("-6", (try lexer.next()).text);
}

test "columns count characters, not bytes" {
    var lexer: Lexer = .init("name \"Côte\" ?");
    _ = try lexer.next();
    _ = try lexer.next();
    try std.testing.expectError(error.UnexpectedCharacter, lexer.next());
    try std.testing.expectEqual(Position{ .line = 1, .column = 13 }, lexer.at); // 14 bytes in, 13 characters
}

test "a string that never ends is an error where it starts" {
    var lexer: Lexer = .init("name \"Heap Hill\n");
    _ = try lexer.next();
    try std.testing.expectError(error.UnterminatedString, lexer.next());
    try std.testing.expectEqual(Position{ .line = 1, .column = 6 }, lexer.at);
}

test "a course file becomes plain course lines and a name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: Problem = undefined;
    const file = try readCourseFile(arena.allocator(),
        \\# Heap Hill: one long drag
        \\name "Heap Hill"
        \\flat 1 km
        \\climb 3 km 8%
        \\descent 500 m -6%
        \\flat 2000
    , &problem);
    try std.testing.expectEqualStrings("Heap Hill", file.name.?);
    try std.testing.expectEqualStrings("flat 1000\nclimb 3000 8\ndescent 500 -6\nflat 2000\n", file.text);
}

test "the old format still reads" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: Problem = undefined;
    const file = try readCourseFile(arena.allocator(), "flat 5000\nclimb 1000 4\n", &problem);
    try std.testing.expect(file.name == null);
    try std.testing.expectEqualStrings("flat 5000\nclimb 1000 4\n", file.text);
}

test "a misspelt terrain is an error with its place and a suggestion" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: Problem = undefined;
    try std.testing.expectError(error.UnknownTerrain, readCourseFile(arena.allocator(), "flat 1 km\n  clmb 2 km 6%\n", &problem));
    try std.testing.expectEqual(Position{ .line = 2, .column = 3 }, problem.at);
    try std.testing.expectEqualStrings("clmb", problem.found);
    try std.testing.expectEqualStrings("climb", problem.suggestion.?);
}

test "a course needs at least one segment" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: Problem = undefined;
    try std.testing.expectError(error.EmptyCourse, readCourseFile(arena.allocator(), "# nothing yet\nname \"Soon\"\n", &problem));
    try std.testing.expectEqual(Position{ .line = 3, .column = 1 }, problem.at); // where the file ends
}

test "a name is limited in characters, not bytes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: Problem = undefined;
    // 24 characters, 35 bytes: fits
    _ = try readCourseFile(arena.allocator(), "name \"Côte de Reñé à Été ôôôôô\"\nflat 1 km", &problem);
    try std.testing.expectError(error.NameTooLong, readCourseFile(arena.allocator(), "name \"Twenty-five characters!!!\"\nflat 1 km", &problem));
}
// #endregion tests
