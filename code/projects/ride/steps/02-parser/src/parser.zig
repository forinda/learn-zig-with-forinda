//! The parser: tokens in, a tree out. Statements by recursive descent (one function per kind of statement), and
//! expressions by precedence climbing (one loop that knows how tightly each operator binds).

const std = @import("std");
const ast = @import("ast.zig");
const lexer = @import("lexer.zig");
const Token = lexer.Token;
const Position = lexer.Position;
const Allocator = std.mem.Allocator;

pub const Error = lexer.Error || error{ Syntax, OutOfMemory };

// #region parser
pub const Parser = struct {
    lex: lexer.Lexer,
    arena: Allocator,
    current: Token = undefined,
    exprs: std.ArrayList(ast.Expr) = .empty,
    /// After `error.Syntax`: what was wrong, and where.
    problem: []const u8 = "",
    problem_at: Position = .{},
    /// How deeply expressions are nested now: a limit, so `((((...` can't overflow the stack.
    nesting: u32 = 0,
    // #endregion parser

    /// Parses a whole script. Everything it allocates (the tree, error messages) is in `arena`.
    pub fn parse(p: *Parser) Error!ast.Script {
        try p.advance();
        const body = try p.block(.end);
        return .{ .body = body, .exprs = p.exprs.items };
    }

    // #region statements
    /// Statements until `stop` (a DEDENT closing a block, or the end of the script).
    fn block(p: *Parser, stop: Token.Kind) Error![]const ast.Stmt {
        var body: std.ArrayList(ast.Stmt) = .empty;
        while (p.current.kind != stop) {
            if (p.current.kind == .indent) return p.fail(p.current.at, "unexpected indent", .{});
            try body.append(p.arena, try p.statement());
        }
        return body.items;
    }

    fn statement(p: *Parser) Error!ast.Stmt {
        const at = p.current.at;
        switch (p.current.kind) {
            .kw_if => return p.ifStatement(),
            .kw_return => {
                try p.advance();
                const value = try p.expression();
                try p.endOfLine();
                return .{ .@"return" = .{ .value = value, .at = at } };
            },
            .name => {
                const name = p.current.text;
                try p.advance();
                try p.expect(.equal, "expected '=' after a name: a line is `name = value`, `return ...` or `if ...:`");
                const value = try p.expression();
                try p.endOfLine();
                return .{ .assign = .{ .name = name, .value = value, .at = at } };
            },
            else => return p.fail(at, "expected a statement (if, return, or name = value), found {s}", .{describe(p.current)}),
        }
    }

    /// `if condition:` and its block, then any `elif`s and an `else`. An `elif` becomes an `if` inside the else.
    fn ifStatement(p: *Parser) Error!ast.Stmt {
        const line = p.current.at.line;
        try p.advance(); // `if` or `elif`
        const condition = try p.expression();
        try p.expect(.colon, "expected ':' after the condition");
        const then = try p.indentedBlock(line);
        var otherwise: []const ast.Stmt = &.{};
        if (p.current.kind == .kw_elif) {
            const one = try p.arena.alloc(ast.Stmt, 1);
            one[0] = try p.ifStatement();
            otherwise = one;
        } else if (p.current.kind == .kw_else) {
            const else_line = p.current.at.line;
            try p.advance();
            try p.expect(.colon, "expected ':' after else");
            otherwise = try p.indentedBlock(else_line);
        }
        return .{ .@"if" = .{ .condition = condition, .then = then, .@"else" = otherwise } };
    }

    /// The block after a `:`: the end of the line, then statements indented further, until they end.
    fn indentedBlock(p: *Parser, line: u32) Error![]const ast.Stmt {
        if (p.current.kind != .newline) return p.fail(p.current.at, "expected the end of the line after ':', found {s}", .{describe(p.current)});
        try p.advance();
        if (p.current.kind != .indent) return p.fail(p.current.at, "expected an indented block after the statement on line {d}", .{line});
        try p.advance();
        const body = try p.block(.dedent);
        try p.advance(); // the DEDENT
        return body;
    }
    // #endregion statements

    fn endOfLine(p: *Parser) Error!void {
        if (p.current.kind != .newline) return p.fail(p.current.at, "expected the end of the line, found {s}", .{describe(p.current)});
        try p.advance();
    }

    // #region expressions
    fn expression(p: *Parser) Error!ast.Index {
        return p.binary(1);
    }

    /// How tightly a binary operator binds (Python's order), or null for a token that isn't one.
    fn precedence(kind: Token.Kind) ?u8 {
        return switch (kind) {
            .kw_or => 1,
            .kw_and => 2,
            // 3 is `not`, which takes one operand: see `prefix`
            .equal_equal, .bang_equal, .less, .less_equal, .greater, .greater_equal => 4,
            .plus, .minus => 5,
            .star, .slash => 6,
            else => null,
        };
    }

    /// Precedence climbing: an operand, then while the next operator binds at least as tightly as `min`, take it
    /// and an operand that binds more tightly than it. `1 + 2 * 3`: the `*` is taken inside the `+`'s right side.
    fn binary(p: *Parser, min: u8) Error!ast.Index {
        var lhs = try p.prefix();
        while (precedence(p.current.kind)) |prec| {
            if (prec < min) break;
            const op_token = p.current;
            try p.advance();
            const rhs = try p.binary(prec + 1); // + 1: left to right, so 8 - 2 - 1 is (8 - 2) - 1
            if (prec == 4 and precedence(p.current.kind) == 4) {
                return p.fail(p.current.at, "comparisons can't be chained: write `a < b and b < c`", .{});
            }
            lhs = try p.add(op_token.at, .{ .binary = .{ .op = binaryOp(op_token.kind), .lhs = lhs, .rhs = rhs } });
        }
        return lhs;
    }
    // #endregion expressions

    // #region prefix
    /// `not x`, `-x`, a number, a name, True, False, or `( ... )`.
    fn prefix(p: *Parser) Error!ast.Index {
        p.nesting += 1;
        defer p.nesting -= 1;
        if (p.nesting > 200) return p.fail(p.current.at, "this expression is nested too deeply", .{});
        const t = p.current;
        switch (t.kind) {
            .kw_not => {
                try p.advance();
                return p.add(t.at, .{ .unary = .{ .op = .not, .operand = try p.binary(4) } }); // not a == b is not (a == b)
            },
            .minus => {
                try p.advance();
                return p.add(t.at, .{ .unary = .{ .op = .neg, .operand = try p.prefix() } });
            },
            .l_paren => {
                try p.advance();
                const inside = try p.expression();
                try p.expect(.r_paren, "expected ')'");
                return inside;
            },
            .number => {
                try p.advance();
                const n = std.fmt.parseFloat(f64, t.text) catch return p.fail(t.at, "'{s}' isn't a number", .{t.text});
                return p.add(t.at, .{ .number = n });
            },
            .name => {
                try p.advance();
                return p.add(t.at, .{ .name = t.text });
            },
            .kw_true, .kw_false => {
                try p.advance();
                return p.add(t.at, .{ .boolean = t.kind == .kw_true });
            },
            else => return p.fail(t.at, "expected a value, found {s}", .{describe(t)}),
        }
    }
    // #endregion prefix

    fn binaryOp(kind: Token.Kind) ast.Op {
        return switch (kind) {
            .kw_or => .@"or",
            .kw_and => .@"and",
            .equal_equal => .eq,
            .bang_equal => .ne,
            .less => .lt,
            .less_equal => .le,
            .greater => .gt,
            .greater_equal => .ge,
            .plus => .add,
            .minus => .sub,
            .star => .mul,
            .slash => .div,
            else => unreachable, // only called for tokens `precedence` knows
        };
    }

    fn add(p: *Parser, at: Position, kind: @FieldType(ast.Expr, "kind")) Error!ast.Index {
        try p.exprs.append(p.arena, .{ .at = at, .kind = kind });
        return @intCast(p.exprs.items.len - 1);
    }

    fn advance(p: *Parser) Error!void {
        p.current = p.lex.next() catch |err| {
            p.problem_at = p.lex.at;
            return err;
        };
    }

    fn expect(p: *Parser, kind: Token.Kind, message: []const u8) Error!void {
        if (p.current.kind != kind) return p.fail(p.current.at, "{s}, found {s}", .{ message, describe(p.current) });
        try p.advance();
    }

    fn fail(p: *Parser, at: Position, comptime fmt: []const u8, args: anytype) Error {
        p.problem = try std.fmt.allocPrint(p.arena, fmt, args);
        p.problem_at = at;
        return error.Syntax;
    }
};

/// A token as an error message names it: its text in quotes, or what it is.
fn describe(t: Token) []const u8 {
    return switch (t.kind) {
        .newline => "the end of the line",
        .indent => "an indent",
        .dedent => "the end of a block",
        .end => "the end of the script",
        else => t.text,
    };
}

/// Parses `text`, or returns the error and fills `problem` and `at`, for the tests and the program.
pub fn parse(arena: Allocator, text: []const u8, problem: *[]const u8, at: *Position) Error!ast.Script {
    var p: Parser = .{ .lex = .init(text), .arena = arena };
    return p.parse() catch |err| {
        problem.* = switch (err) {
            error.Syntax => p.problem,
            error.OutOfMemory => "out of memory",
            else => |e| lexer.describe(e),
        };
        at.* = p.problem_at;
        return err;
    };
}

/// The tree of `text` written out, for the tests.
fn tree(arena: Allocator, text: []const u8) ![]const u8 {
    var problem: []const u8 = "";
    var at: Position = .{};
    const script = try parse(arena, text, &problem, &at);
    var out: std.Io.Writer.Allocating = .init(arena);
    try ast.print(&out.writer, script, script.body, 0);
    return out.written();
}

// #region test-precedence
test "precedence and grouping, as in Python" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("(= x (+ 1 (* 2 3)))\n", try tree(a, "x = 1 + 2 * 3"));
    try std.testing.expectEqualStrings("(= x (* (+ 1 2) 3))\n", try tree(a, "x = (1 + 2) * 3"));
    try std.testing.expectEqualStrings("(= x (- (- 8 2) 1))\n", try tree(a, "x = 8 - 2 - 1"));
    try std.testing.expectEqualStrings("(= x (or a (and b c)))\n", try tree(a, "x = a or b and c"));
    try std.testing.expectEqualStrings("(= x (and (not (== a b)) c))\n", try tree(a, "x = not a == b and c"));
    try std.testing.expectEqualStrings("(= x (< (- energy) (* 2 3)))\n", try tree(a, "x = -energy < 2 * 3"));
}
// #endregion test-precedence

test "if, elif, else: an elif is an if inside the else" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const text =
        \\if a:
        \\    return attack
        \\elif b:
        \\    return recover
        \\else:
        \\    return steady
        \\
    ;
    try std.testing.expectEqualStrings(
        \\(if a
        \\  (return attack)
        \\ else
        \\  (if b
        \\    (return recover)
        \\   else
        \\    (return steady)
        \\  )
        \\)
        \\
    , try tree(arena.allocator(), text));
}

test "errors say what and where" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const cases = [_]struct { []const u8, []const u8, u32, u32 }{
        .{ "if energy < 20\n    return recover\n", "expected ':' after the condition, found the end of the line", 1, 15 },
        .{ "if x:\nreturn attack\n", "expected an indented block after the statement on line 1", 2, 1 },
        .{ "x = 1\n    y = 2\n", "unexpected indent", 2, 1 },
        .{ "x = 1 +\n", "expected a value, found the end of the line", 1, 8 },
        .{ "x = 1 < 2 < 3\n", "comparisons can't be chained: write `a < b and b < c`", 1, 11 },
        .{ "5 = x\n", "expected a statement (if, return, or name = value), found 5", 1, 1 },
    };
    for (cases) |c| {
        var problem: []const u8 = "";
        var at: Position = .{};
        try std.testing.expectError(error.Syntax, parse(arena.allocator(), c[0], &problem, &at));
        try std.testing.expectEqualStrings(c[1], problem);
        try std.testing.expectEqual(Position{ .line = c[2], .column = c[3] }, at);
    }
}

// #region fuzz
test "damaged scripts: a tree or an error, never a crash; and nesting has a limit" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const script =
        \\if energy < 20:
        \\    return recover
        \\if plan == recover and energy < 60:
        \\    return recover
        \\if to_go < 1000:
        \\    return attack
        \\if terrain == climb and keen and energy > 50:
        \\    return attack
        \\return steady
        \\
    ;
    var prng: std.Random.DefaultPrng = .init(7);
    const r = prng.random();
    var buffer: [script.len + 8]u8 = undefined;
    for (0..20_000) |_| {
        _ = arena.reset(.retain_capacity);
        var len = script.len;
        @memcpy(buffer[0..len], script);
        for (0..r.uintAtMost(u8, 3)) |_| { // delete a piece, or put a random character somewhere
            const at = r.uintLessThan(usize, len);
            if (r.boolean()) {
                const n = @min(r.uintAtMost(usize, 6), len - at);
                std.mem.copyForwards(u8, buffer[at .. len - n], buffer[at + n .. len]);
                len -= n;
            } else if (len < buffer.len) {
                std.mem.copyBackwards(u8, buffer[at + 1 .. len + 1], buffer[at..len]);
                buffer[at] = " \n:()=<>+-*/#xa1\t"[r.uintLessThan(usize, 17)];
                len += 1;
            }
        }
        var problem: []const u8 = "";
        var at: Position = .{};
        _ = parse(arena.allocator(), buffer[0..len], &problem, &at) catch |e| switch (e) {
            error.OutOfMemory => return e,
            else => {}, // a syntax error, said properly: what we want
        };
    }
    var deep: std.ArrayList(u8) = .empty;
    try deep.appendSlice(arena.allocator(), "x = ");
    try deep.appendNTimes(arena.allocator(), '(', 10_000);
    try deep.append(arena.allocator(), '1');
    try deep.appendNTimes(arena.allocator(), ')', 10_000);
    var problem: []const u8 = "";
    var at: Position = .{};
    try std.testing.expectError(error.Syntax, parse(arena.allocator(), deep.items, &problem, &at));
    try std.testing.expectEqualStrings("this expression is nested too deeply", problem);
}
// #endregion fuzz
