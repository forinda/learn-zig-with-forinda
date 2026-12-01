//! The virtual machine: runs compiled instructions, one after another, with a stack for values in flight and a slot
//! for each local. One loop and one switch: no tree to walk, no names to look up.

const std = @import("std");
const value = @import("value.zig");
const compile = @import("compile.zig");
const eval = @import("eval.zig");
const Value = value.Value;
const Plan = value.Plan;

// #region run
/// The plan `code` gives for these inputs. Like the tree-walker, it can't fail: the checker saw to that, and the
/// compiler keeps the stack within its 256 places (expressions are nested at most 200 deep).
pub fn run(code: compile.Code, inputs: value.Inputs) Plan {
    var stack: [256]Value = undefined;
    var top: usize = 0;
    var slots: [256]Value = undefined;
    var pc: usize = 0;
    while (true) {
        const instr = code.instrs[pc];
        pc += 1;
        switch (instr) {
            .push => |v| {
                stack[top] = v;
                top += 1;
            },
            .load_input => |input| {
                stack[top] = switch (input) {
                    .energy => .{ .number = inputs.energy },
                    .to_go => .{ .number = inputs.to_go },
                    .terrain => .{ .terrain = inputs.terrain },
                    .keen => .{ .boolean = inputs.keen },
                    .plan => .{ .plan = inputs.plan },
                };
                top += 1;
            },
            // #endregion run
            .load => |s| {
                stack[top] = slots[s];
                top += 1;
            },
            .store => |s| {
                top -= 1;
                slots[s] = stack[top];
            },
            .unary => |op| stack[top - 1] = switch (op) {
                .not => .{ .boolean = !stack[top - 1].boolean },
                .neg => .{ .number = -stack[top - 1].number },
                else => unreachable,
            },
            // #region binary
            .binary => |op| {
                top -= 1;
                const l = stack[top - 1];
                const r = stack[top];
                stack[top - 1] = switch (op) {
                    .eq => .{ .boolean = std.meta.eql(l, r) },
                    .ne => .{ .boolean = !std.meta.eql(l, r) },
                    else => eval.arithmetic(op, l.number, r.number),
                };
            },
            .jump => |to| pc = to,
            .jump_if_false => |to| {
                top -= 1;
                if (!stack[top].boolean) pc = to;
            },
            .jump_if_false_or_pop => |to| if (!stack[top - 1].boolean) {
                pc = to;
            } else {
                top -= 1;
            },
            // #endregion binary
            .jump_if_true_or_pop => |to| if (stack[top - 1].boolean) {
                pc = to;
            } else {
                top -= 1;
            },
            .@"return" => return stack[top - 1].plan,
            .end => return .steady,
        }
    }
}

/// Checks and compiles `text`, for the tests and the benchmark.
pub fn build(arena: std.mem.Allocator, text: []const u8) !struct { @import("ast.zig").Script, compile.Code } {
    var problem: []const u8 = "";
    var at: @import("lexer.zig").Position = .{};
    const script = try @import("check.zig").checkText(arena, text, &problem, &at);
    var c: compile.Compiler = .{ .arena = arena, .script = script };
    return .{ script, try c.compile() };
}

// #region generator
/// A random script that the checker accepts: ifs, elifs and elses, locals, and expressions of every kind, nested.
const Generator = struct {
    r: std.Random,
    w: *std.Io.Writer,
    locals: u8 = 0, // n0, n1, ...: numbers assigned at the top level

    fn script(g: *Generator) !void {
        for (0..g.r.uintAtMost(u8, 2)) |_| {
            try g.w.print("n{d} = ", .{g.locals});
            try g.number(2);
            try g.w.writeAll("\n");
            g.locals += 1;
        }
        for (0..1 + g.r.uintAtMost(u8, 3)) |_| try g.statement(0, 2);
        try g.w.print("return {s}\n", .{@tagName(g.r.enumValue(Plan))});
    }

    fn statement(g: *Generator, indent: usize, depth: u8) !void {
        try g.w.splatByteAll(' ', indent);
        try g.w.writeAll("if ");
        try g.boolean(3);
        try g.w.writeAll(":\n");
        if (depth > 0 and g.r.boolean()) try g.statement(indent + 4, depth - 1);
        try g.w.splatByteAll(' ', indent + 4);
        try g.w.print("return {s}\n", .{@tagName(g.r.enumValue(Plan))});
        if (g.r.boolean()) {
            try g.w.splatByteAll(' ', indent);
            try g.w.writeAll(if (g.r.boolean()) "else:\n" else "elif keen:\n");
            try g.w.splatByteAll(' ', indent + 4);
            try g.w.print("return {s}\n", .{@tagName(g.r.enumValue(Plan))});
        }
    }

    fn boolean(g: *Generator, depth: u8) !void {
        switch (if (depth == 0) g.r.uintLessThan(u8, 3) else g.r.uintLessThan(u8, 7)) {
            0 => try g.w.writeAll(if (g.r.boolean()) "keen" else "True"),
            1 => try g.w.print("terrain == {s}", .{@tagName(g.r.enumValue(value.Terrain))}),
            2 => try g.w.print("plan != {s}", .{@tagName(g.r.enumValue(Plan))}),
            3, 4 => {
                try g.w.writeAll("(");
                try g.boolean(depth - 1);
                try g.w.writeAll(if (g.r.boolean()) " and " else " or ");
                try g.boolean(depth - 1);
                try g.w.writeAll(")");
            },
            5 => {
                try g.w.writeAll("not ");
                try g.boolean(depth - 1);
            },
            else => {
                try g.number(depth - 1);
                const comparisons = [_][]const u8{ " < ", " <= ", " > ", " >= ", " == ", " != " };
                try g.w.writeAll(comparisons[g.r.uintLessThan(usize, comparisons.len)]);
                try g.number(depth - 1);
            },
        }
    }

    fn number(g: *Generator, depth: u8) !void {
        switch (if (depth == 0) g.r.uintLessThan(u8, 3) else g.r.uintLessThan(u8, 5)) {
            0 => try g.w.writeAll(if (g.r.boolean()) "energy" else "to_go"),
            1 => try g.w.print("{d}", .{g.r.uintAtMost(u16, 2000)}),
            2 => if (g.locals > 0) try g.w.print("n{d}", .{g.r.uintLessThan(u8, g.locals)}) else try g.w.writeAll("energy"),
            else => {
                try g.w.writeAll("(");
                try g.number(depth - 1);
                const operators = [_][]const u8{ " + ", " - ", " * ", " / " };
                try g.w.writeAll(operators[g.r.uintLessThan(usize, operators.len)]);
                try g.number(depth - 1);
                try g.w.writeAll(")");
            },
        }
    }
};
// #endregion generator

// #region test-agree
test "the VM and the tree-walker agree, on 2000 random scripts with 50 random inputs each" {
    var prng: std.Random.DefaultPrng = .init(11);
    const r = prng.random();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for (0..2000) |_| {
        _ = arena.reset(.retain_capacity);
        var text: std.Io.Writer.Allocating = .init(arena.allocator());
        var g: Generator = .{ .r = r, .w = &text.writer };
        try g.script();
        const script, const code = try build(arena.allocator(), text.written());
        var e: eval.Evaluator = .{ .script = script, .gpa = std.testing.allocator };
        defer e.deinit();
        for (0..50) |_| {
            const in: value.Inputs = .{ .energy = r.float(f64) * 100, .to_go = r.float(f64) * 3000, .terrain = r.enumValue(value.Terrain), .keen = r.boolean(), .plan = r.enumValue(Plan) };
            try std.testing.expectEqual(try e.run(in), run(code, in));
        }
    }
}
// #endregion test-agree

test "and and or skip their right side: the instructions" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    _, const code = try build(arena.allocator(), "if energy < 20 and keen:\n    return recover\n");
    var out: std.Io.Writer.Allocating = .init(arena.allocator());
    try compile.disassemble(&out.writer, code);
    try std.testing.expectEqualStrings(
        \\  1    0  load_input            energy
        \\       1  push                  20
        \\       2  binary                <
        \\       3  jump_if_false_or_pop  to 5
        \\       4  load_input            keen
        \\       5  jump_if_false         to 8
        \\  2    6  push                  recover
        \\       7  return
        \\       8  end
        \\
    , out.written());
}
