//! The lexer: a script's text cut into tokens, with Python's rule for blocks: a line indented further than the one
//! before opens a block (INDENT), and a line indented less closes blocks (one DEDENT each).

const std = @import("std");

// #region tokens
/// A place in a script: line and column, both counted from 1.
pub const Position = struct { line: u32 = 1, column: u32 = 1 };

pub const Token = struct {
    kind: Kind,
    text: []const u8, // the token's own characters in the script ("" for newline, indent, dedent and end)
    at: Position,

    pub const Kind = enum {
        name,
        number,
        kw_if,
        kw_elif,
        kw_else,
        kw_return,
        kw_and,
        kw_or,
        kw_not,
        kw_true,
        kw_false,
        l_paren,
        r_paren,
        colon,
        equal,
        plus,
        minus,
        star,
        slash,
        equal_equal,
        bang_equal,
        less,
        less_equal,
        greater,
        greater_equal,
        newline,
        indent,
        dedent,
        end,
    };
};

/// The words that are part of the language, and can't be names.
const keywords = std.StaticStringMap(Token.Kind).initComptime(.{
    .{ "if", .kw_if },       .{ "elif", .kw_elif }, .{ "else", .kw_else }, .{ "return", .kw_return },
    .{ "and", .kw_and },     .{ "or", .kw_or },     .{ "not", .kw_not },   .{ "True", .kw_true },
    .{ "False", .kw_false },
});
// #endregion tokens

pub const Error = error{ UnexpectedCharacter, TabIndent, BadDedent, TooDeep };

/// What each error means, in Python's words where Python has them.
pub fn describe(err: Error) []const u8 {
    return switch (err) {
        error.UnexpectedCharacter => "unexpected character",
        error.TabIndent => "indent with spaces, not tabs",
        error.BadDedent => "unindent does not match any outer indentation level",
        error.TooDeep => "too many levels of indentation",
    };
}

// #region lexer
pub const Lexer = struct {
    text: []const u8,
    pos: usize = 0,
    at: Position = .{}, // where `pos` is; after an error, where the problem is
    /// The indent widths of the blocks open now: 0 for the top level, then one per block.
    indents: [32]u32 = @splat(0),
    depth: usize = 1,
    /// DEDENTs still to hand out: closing several blocks at once is several tokens.
    dedents: u32 = 0,
    line_start: bool = true,
    last: Token.Kind = .newline,
    // #endregion lexer

    pub fn init(text: []const u8) Lexer {
        return .{ .text = text };
    }

    // #region next
    pub fn next(l: *Lexer) Error!Token {
        const t = try l.scan();
        l.last = t.kind;
        return t;
    }

    fn scan(l: *Lexer) Error!Token {
        if (l.dedents > 0) {
            l.dedents -= 1;
            return l.token(.dedent, l.pos, l.at);
        }
        if (l.line_start) {
            l.line_start = false;
            if (try l.indentation()) |t| return t;
        }
        const State = enum { start, comment, name, number };
        var start = l.pos;
        var start_at = l.at;
        state: switch (State.start) {
            .start => {
                start = l.pos;
                start_at = l.at;
                if (l.pos == l.text.len) return l.finish();
                switch (l.text[l.pos]) {
                    ' ', '\t', '\r' => {
                        l.advance();
                        continue :state .start;
                    },
                    '#' => continue :state .comment,
                    '\n' => {
                        l.advance();
                        l.line_start = true;
                        return l.token(.newline, start, start_at);
                    },
                    'a'...'z', 'A'...'Z', '_' => continue :state .name,
                    '0'...'9' => continue :state .number,
                    else => return l.symbol(start, start_at),
                }
            },
            .comment => {
                while (l.pos < l.text.len and l.text[l.pos] != '\n') l.advance();
                continue :state .start;
            },
            .name => {
                while (l.pos < l.text.len and (std.ascii.isAlphanumeric(l.text[l.pos]) or l.text[l.pos] == '_')) l.advance();
                return l.token(keywords.get(l.text[start..l.pos]) orelse .name, start, start_at);
            },
            .number => {
                while (l.pos < l.text.len and (std.ascii.isDigit(l.text[l.pos]) or l.text[l.pos] == '.')) l.advance();
                return l.token(.number, start, start_at);
            },
        }
    }
    // #endregion next

    // #region indentation
    /// At the start of a line: skip blank and comment-only lines (they don't count, as in Python), then compare
    /// this line's indent with the open blocks'. Further in: INDENT. Back out: a DEDENT per block closed, and the
    /// width must be one seen before. The same: nothing.
    fn indentation(l: *Lexer) Error!?Token {
        while (true) {
            const line_at = l.at;
            var width: u32 = 0;
            while (l.pos < l.text.len and l.text[l.pos] == ' ') : (width += 1) l.advance();
            if (l.pos == l.text.len) return null; // spaces at the very end: nothing more
            switch (l.text[l.pos]) {
                '\n', '\r', '#' => { // a blank or comment-only line
                    while (l.pos < l.text.len and l.text[l.pos] != '\n') l.advance();
                    if (l.pos < l.text.len) l.advance();
                    continue;
                },
                '\t' => return error.TabIndent,
                else => {},
            }
            const top = l.indents[l.depth - 1];
            if (width > top) {
                if (l.depth == l.indents.len) return error.TooDeep;
                l.indents[l.depth] = width;
                l.depth += 1;
                return l.token(.indent, l.pos, line_at);
            }
            if (width < top) {
                var closed: u32 = 0;
                while (l.indents[l.depth - 1] > width) : (closed += 1) l.depth -= 1;
                if (l.indents[l.depth - 1] != width) return error.BadDedent;
                l.dedents = closed - 1;
                return l.token(.dedent, l.pos, l.at);
            }
            return null;
        }
    }
    // #endregion indentation

    /// The end of the text: a NEWLINE if the last line didn't have one, a DEDENT for every block still open, then END.
    fn finish(l: *Lexer) Token {
        if (l.last != .newline and l.last != .dedent and l.last != .indent) return l.token(.newline, l.pos, l.at);
        if (l.depth > 1) {
            l.dedents = @intCast(l.depth - 2);
            l.depth = 1;
            return l.token(.dedent, l.pos, l.at);
        }
        return l.token(.end, l.pos, l.at);
    }

    /// Punctuation and operators, the two-character ones (`==`, `<=`) checked first.
    fn symbol(l: *Lexer, start: usize, start_at: Position) Error!Token {
        const two = if (l.pos + 1 < l.text.len) l.text[l.pos .. l.pos + 2] else "";
        const pairs = [_]struct { []const u8, Token.Kind }{
            .{ "==", .equal_equal }, .{ "!=", .bang_equal }, .{ "<=", .less_equal }, .{ ">=", .greater_equal },
        };
        for (pairs) |p| if (std.mem.eql(u8, two, p[0])) {
            l.advance();
            l.advance();
            return l.token(p[1], start, start_at);
        };
        const kind: Token.Kind = switch (l.text[l.pos]) {
            '(' => .l_paren,
            ')' => .r_paren,
            ':' => .colon,
            '=' => .equal,
            '+' => .plus,
            '-' => .minus,
            '*' => .star,
            '/' => .slash,
            '<' => .less,
            '>' => .greater,
            else => return error.UnexpectedCharacter,
        };
        l.advance();
        return l.token(kind, start, start_at);
    }

    fn advance(l: *Lexer) void {
        if (l.text[l.pos] == '\n') {
            l.at.line += 1;
            l.at.column = 1;
        } else l.at.column += 1;
        l.pos += 1;
    }

    fn token(l: *const Lexer, kind: Token.Kind, start: usize, at: Position) Token {
        return .{ .kind = kind, .text = l.text[start..l.pos], .at = at };
    }
};

/// Every token's kind in `text`, for the tests.
fn kinds(text: []const u8, buffer: []Token.Kind) Error![]Token.Kind {
    var l: Lexer = .init(text);
    var n: usize = 0;
    while (true) {
        const t = try l.next();
        buffer[n] = t.kind;
        n += 1;
        if (t.kind == .end) return buffer[0..n];
    }
}

test "a line of tokens, with keywords told apart from names" {
    var buffer: [32]Token.Kind = undefined;
    try std.testing.expectEqualSlices(Token.Kind, &.{
        .kw_if,  .name,      .less_equal, .number,  .kw_and, .kw_not, .name, .colon, .newline,
        .indent, .kw_return, .name,       .newline, .dedent, .end,
    }, try kinds("if energy <= 20.5 and not keen:\n    return recover\n", &buffer));
}

// #region test-indent
test "blocks open and close by indentation; blank and comment lines don't count" {
    var buffer: [32]Token.Kind = undefined;
    const text =
        \\if a:
        \\    if b:
        \\
        \\        # nothing to see
        \\        return attack
        \\return steady
    ; // no newline at the end: one is added
    try std.testing.expectEqualSlices(Token.Kind, &.{
        .kw_if,   .name,   .colon,     .newline,
        .indent,  .kw_if,  .name,      .colon,
        .newline, .indent, .kw_return, .name,
        .newline,
        .dedent, .dedent, .kw_return, .name, .newline, // two blocks closed by one line: two DEDENTs
        .end,
    }, try kinds(text, &buffer));
}
// #endregion test-indent

test "positions: line and column of each token" {
    var l: Lexer = .init("x = 1\n  # note\ny == 2");
    const expected = [_]struct { Token.Kind, u32, u32 }{
        .{ .name, 1, 1 }, .{ .equal, 1, 3 },       .{ .number, 1, 5 }, .{ .newline, 1, 6 },
        .{ .name, 3, 1 }, .{ .equal_equal, 3, 3 }, .{ .number, 3, 6 },
    };
    for (expected) |e| {
        const t = try l.next();
        try std.testing.expectEqual(e[0], t.kind);
        try std.testing.expectEqual(Position{ .line = e[1], .column = e[2] }, t.at);
    }
}

test "errors, and where they are" {
    var buffer: [32]Token.Kind = undefined;
    try std.testing.expectError(error.BadDedent, kinds("if x:\n  y = 1\n z = 2\n", &buffer));
    try std.testing.expectError(error.TabIndent, kinds("if x:\n\ty = 1\n", &buffer));
    var l: Lexer = .init("x = 3 $ 4");
    for (0..3) |_| _ = try l.next();
    try std.testing.expectError(error.UnexpectedCharacter, l.next());
    try std.testing.expectEqual(Position{ .line = 1, .column = 7 }, l.at);
}
