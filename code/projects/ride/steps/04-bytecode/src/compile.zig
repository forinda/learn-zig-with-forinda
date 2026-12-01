//! The compiler: a checked tree in, a flat list of instructions out, for a small stack machine (vm.zig). Names are
//! resolved now, once: an input becomes "load input 2", a local becomes "load slot 0". Running no longer looks
//! anything up by name.

const std = @import("std");
const ast = @import("ast.zig");
const value = @import("value.zig");
const Value = value.Value;
const Allocator = std.mem.Allocator;

// #region instr
/// The race's inputs, by number instead of by name.
pub const Input = enum { energy, to_go, terrain, keen, plan };

/// One instruction. Most take their operands from the top of the stack and push their result.
pub const Instr = union(enum) {
    push: Value, // a constant: 20, True, climb, attack
    load_input: Input,
    load: u8, // a local, by slot
    store: u8, // pop into a local
    unary: ast.Op, // not, -
    binary: ast.Op, // pop two, push one
    jump: u32, // go to this instruction
    jump_if_false: u32, // pop; jump if it was False
    jump_if_false_or_pop: u32, // `and`: if the top is False, leave it and jump; else pop it
    jump_if_true_or_pop: u32, // `or`: the same, for True
    @"return", // pop a plan: the answer
    end, // fell off the end: steady
};
// #endregion instr

pub const Code = struct {
    instrs: []const Instr,
    lines: []const u32, // each instruction's source line, for `ride disasm`
    locals: u8, // how many slots the script uses
};

// #region compiler
pub const Compiler = struct {
    arena: Allocator,
    script: ast.Script,
    instrs: std.ArrayList(Instr) = .empty,
    lines: std.ArrayList(u32) = .empty,
    slots: std.StringHashMapUnmanaged(u8) = .empty,
    line: u32 = 1,

    pub fn compile(c: *Compiler) !Code {
        try c.block(c.script.body);
        try c.emit(.end);
        return .{ .instrs = c.instrs.items, .lines = c.lines.items, .locals = @intCast(c.slots.count()) };
    }
    // #endregion compiler

    // #region statements
    fn block(c: *Compiler, body: []const ast.Stmt) error{ OutOfMemory, TooManyLocals }!void {
        for (body) |stmt| switch (stmt) {
            .assign => |a| {
                c.line = a.at.line;
                try c.expr(a.value);
                try c.emit(.{ .store = try c.slot(a.name) });
            },
            .@"return" => |r| {
                c.line = r.at.line;
                try c.expr(r.value);
                try c.emit(.@"return");
            },
            .@"if" => |i| {
                c.line = c.script.exprs[i.condition].at.line;
                try c.expr(i.condition);
                const to_else = try c.emitJump(.{ .jump_if_false = undefined });
                try c.block(i.then);
                if (i.@"else".len == 0) {
                    c.patch(to_else);
                } else {
                    const to_end = try c.emitJump(.{ .jump = undefined });
                    c.patch(to_else);
                    try c.block(i.@"else");
                    c.patch(to_end);
                }
            },
        };
    }
    // #endregion statements

    // #region expressions
    fn expr(c: *Compiler, index: ast.Index) error{ OutOfMemory, TooManyLocals }!void {
        switch (c.script.exprs[index].kind) {
            .number => |n| try c.emit(.{ .push = .{ .number = n } }),
            .boolean => |b| try c.emit(.{ .push = .{ .boolean = b } }),
            .name => |n| {
                if (std.meta.stringToEnum(Input, n)) |input| return c.emit(.{ .load_input = input });
                if (value.builtin(n, .{})) |constant| return c.emit(.{ .push = constant }); // climb, attack...
                try c.emit(.{ .load = c.slots.get(n).? }); // the checker made sure it has a value
            },
            .unary => |u| {
                try c.expr(u.operand);
                try c.emit(.{ .unary = u.op });
            },
            .binary => |b| switch (b.op) {
                // `a and b`: if a is False, that's the answer, and b is never looked at
                .@"and", .@"or" => {
                    try c.expr(b.lhs);
                    const skip = try c.emitJump(if (b.op == .@"and") .{ .jump_if_false_or_pop = undefined } else .{ .jump_if_true_or_pop = undefined });
                    try c.expr(b.rhs);
                    c.patch(skip);
                },
                else => {
                    try c.expr(b.lhs);
                    try c.expr(b.rhs);
                    try c.emit(.{ .binary = b.op });
                },
            },
        }
    }
    // #endregion expressions

    fn slot(c: *Compiler, name: []const u8) !u8 {
        const entry = try c.slots.getOrPut(c.arena, name);
        if (!entry.found_existing) {
            if (c.slots.count() > 255) return error.TooManyLocals;
            entry.value_ptr.* = @intCast(c.slots.count() - 1);
        }
        return entry.value_ptr.*;
    }

    fn emit(c: *Compiler, instr: Instr) !void {
        try c.instrs.append(c.arena, instr);
        try c.lines.append(c.arena, c.line);
    }

    // #region patch
    /// A jump whose target isn't known yet: emitted now, and `patch`ed when the compiler gets there.
    fn emitJump(c: *Compiler, instr: Instr) !usize {
        try c.emit(instr);
        return c.instrs.items.len - 1;
    }

    fn patch(c: *Compiler, at: usize) void {
        const here: u32 = @intCast(c.instrs.items.len);
        switch (c.instrs.items[at]) {
            inline .jump, .jump_if_false, .jump_if_false_or_pop, .jump_if_true_or_pop => |_, tag| c.instrs.items[at] = @unionInit(Instr, @tagName(tag), here),
            else => unreachable,
        }
    }
    // #endregion patch
};

// #region disasm
/// The instructions written out, one a line, with the source line each came from (as Python's `dis` shows).
pub fn disassemble(w: *std.Io.Writer, code: Code) !void {
    var last_line: u32 = 0;
    for (code.instrs, code.lines, 0..) |instr, line, i| {
        if (line != last_line) try w.print("{d:>3}", .{line}) else try w.writeAll("   ");
        last_line = line;
        try w.print("  {d:>3}  {s}", .{ i, @tagName(instr) });
        if (instr != .@"return" and instr != .end) try w.splatByteAll(' ', 22 - @tagName(instr).len);
        switch (instr) {
            .push => |v| switch (v) {
                .number => |n| try w.print("{d}", .{n}),
                .boolean => |b| try w.writeAll(if (b) "True" else "False"),
                inline .terrain, .plan => |e| try w.writeAll(@tagName(e)),
            },
            .load_input => |input| try w.writeAll(@tagName(input)),
            .load, .store => |s| try w.print("slot {d}", .{s}),
            .unary, .binary => |op| try w.writeAll(ast.symbol(op)),
            .jump, .jump_if_false, .jump_if_false_or_pop, .jump_if_true_or_pop => |to| try w.print("to {d}", .{to}),
            .@"return", .end => {},
        }
        try w.writeAll("\n");
    }
}
// #endregion disasm
