//! The tree a script becomes: statements, and the expressions in them. Expressions live in one array and point at
//! each other by index, not by pointer: one allocation to free, and the whole tree is plain data.

const std = @import("std");
const Position = @import("lexer.zig").Position;

// #region ast
/// An expression's place in `Script.exprs`.
pub const Index = u32;

pub const Op = enum { add, sub, mul, div, eq, ne, lt, le, gt, ge, @"and", @"or", not, neg };

pub const Expr = struct {
    at: Position, // where it starts in the script, for errors
    kind: union(enum) {
        number: f64,
        boolean: bool,
        name: []const u8,
        unary: struct { op: Op, operand: Index },
        binary: struct { op: Op, lhs: Index, rhs: Index },
    },
};

pub const Stmt = union(enum) {
    assign: struct { name: []const u8, value: Index, at: Position },
    @"return": struct { value: Index, at: Position },
    /// `elif` is an `if` inside the `else`, as Python itself treats it.
    @"if": struct { condition: Index, then: []const Stmt, @"else": []const Stmt },
};

pub const Script = struct {
    body: []const Stmt,
    exprs: []const Expr,
};
// #endregion ast

// #region print
/// The tree written out with brackets, one statement a line: `(if (< energy 20) (return recover))`. For `ride tree`
/// and the tests: precedence shows as nesting.
pub fn print(w: *std.Io.Writer, script: Script, body: []const Stmt, depth: usize) !void {
    for (body) |stmt| {
        try w.splatByteAll(' ', depth * 2);
        switch (stmt) {
            .assign => |a| {
                try w.print("(= {s} ", .{a.name});
                try printExpr(w, script, a.value);
                try w.writeAll(")\n");
            },
            .@"return" => |r| {
                try w.writeAll("(return ");
                try printExpr(w, script, r.value);
                try w.writeAll(")\n");
            },
            .@"if" => |i| {
                try w.writeAll("(if ");
                try printExpr(w, script, i.condition);
                try w.writeAll("\n");
                try print(w, script, i.then, depth + 1);
                if (i.@"else".len > 0) {
                    try w.splatByteAll(' ', depth * 2);
                    try w.writeAll(" else\n");
                    try print(w, script, i.@"else", depth + 1);
                }
                try w.splatByteAll(' ', depth * 2);
                try w.writeAll(")\n");
            },
        }
    }
}
// #endregion print

pub fn printExpr(w: *std.Io.Writer, script: Script, index: Index) !void {
    switch (script.exprs[index].kind) {
        .number => |n| try w.print("{d}", .{n}),
        .boolean => |b| try w.writeAll(if (b) "True" else "False"),
        .name => |n| try w.writeAll(n),
        .unary => |u| {
            try w.print("({s} ", .{symbol(u.op)});
            try printExpr(w, script, u.operand);
            try w.writeAll(")");
        },
        .binary => |b| {
            try w.print("({s} ", .{symbol(b.op)});
            try printExpr(w, script, b.lhs);
            try w.writeAll(" ");
            try printExpr(w, script, b.rhs);
            try w.writeAll(")");
        },
    }
}

pub fn symbol(op: Op) []const u8 {
    return switch (op) {
        .add => "+",
        .sub => "-",
        .mul => "*",
        .div => "/",
        .eq => "==",
        .ne => "!=",
        .lt => "<",
        .le => "<=",
        .gt => ">",
        .ge => ">=",
        .@"and" => "and",
        .@"or" => "or",
        .not => "not",
        .neg => "-",
    };
}
