//! ride: a small language for computer riders' tactics, and its interpreter.
//!
//!     zig build run -- check riders/default.ride
//!     zig build run -- run riders/default.ride --energy 30 --to-go 800 --terrain climb --keen

const std = @import("std");
const lexer = @import("lexer.zig");
const ast = @import("ast.zig");
const parser = @import("parser.zig");
const check = @import("check.zig");
const value = @import("value.zig");
const compile = @import("compile.zig");
const vm = @import("vm.zig");

const usage =
    \\usage: ride tokens|check|tree|disasm <file.ride>
    \\       ride run <file.ride> [--energy N] [--to-go M] [--terrain flat|climb|descent] [--keen] [--plan P]
    \\
;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena.allocator();
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(arena);
    if (args.len < 3) return out.writeAll(usage);
    const command = std.meta.stringToEnum(enum { tokens, check, tree, disasm, run }, args[1]) orelse return out.writeAll(usage);
    const inputs = parseInputs(args[3..]) catch return out.writeAll(usage);
    if (command != .run and args.len != 3) return out.writeAll(usage);
    const path = args[2];
    const text = try std.Io.Dir.cwd().readFileAlloc(io, path, arena, .limited(1024 * 1024));

    if (command == .tokens) return tokens(out, path, text);
    var problem: []const u8 = "";
    var at: lexer.Position = .{};
    const script = check.checkText(arena, text, &problem, &at) catch |err| switch (err) {
        error.OutOfMemory => return err,
        else => return report(out, path, text, at, problem),
    };
    switch (command) {
        .check => try out.print("{s}: ok, {d} statements\n", .{ path, script.body.len }),
        .tree => try ast.print(out, script, script.body, 0),
        .run, .disasm => {
            var c: compile.Compiler = .{ .arena = arena, .script = script };
            const code = try c.compile();
            if (command == .disasm) return compile.disassemble(out, code);
            try out.print("{s}\n", .{@tagName(vm.run(code, inputs))}); // the machine, from this step on
        },
        .tokens => unreachable,
    }
}

/// `--energy 30 --to-go 800 --terrain climb --keen --plan recover`: the race's inputs, by hand.
fn parseInputs(args: []const [:0]const u8) !value.Inputs {
    var in: value.Inputs = .{};
    var i: usize = 0;
    while (i < args.len) : (i += 1) {
        const a = args[i];
        if (std.mem.eql(u8, a, "--keen")) {
            in.keen = true;
            continue;
        }
        if (i + 1 >= args.len) return error.Usage;
        i += 1;
        const v = args[i];
        if (std.mem.eql(u8, a, "--energy")) {
            in.energy = try std.fmt.parseFloat(f64, v);
        } else if (std.mem.eql(u8, a, "--to-go")) {
            in.to_go = try std.fmt.parseFloat(f64, v);
        } else if (std.mem.eql(u8, a, "--terrain")) {
            in.terrain = std.meta.stringToEnum(value.Terrain, v) orelse return error.Usage;
        } else if (std.mem.eql(u8, a, "--plan")) {
            in.plan = std.meta.stringToEnum(value.Plan, v) orelse return error.Usage;
        } else return error.Usage;
    }
    return in;
}

// #region report
/// An error as Zig and Python show theirs: where, what, the line itself, and a caret under the place.
fn report(out: *std.Io.Writer, path: []const u8, text: []const u8, at: lexer.Position, problem: []const u8) !void {
    try out.print("{s}:{d}:{d}: error: {s}\n", .{ path, at.line, at.column, problem });
    var lines = std.mem.splitScalar(u8, text, '\n');
    var n: u32 = 1;
    while (lines.next()) |line| : (n += 1) if (n == at.line) {
        try out.print("    {s}\n    ", .{line});
        try out.splatByteAll(' ', at.column - 1);
        try out.writeAll("^\n");
        return;
    };
}
// #endregion report

fn tokens(out: *std.Io.Writer, path: []const u8, text: []const u8) !void {
    var l: lexer.Lexer = .init(text);
    while (true) {
        const t = l.next() catch |err| return report(out, path, text, l.at, lexer.describe(err));
        const shown = if (t.kind == .newline) "" else t.text; // a newline's text is the line break itself
        try out.print("{d}:{d} {s} {s}\n", .{ t.at.line, t.at.column, @tagName(t.kind), shown });
        if (t.kind == .end) break;
    }
}

test {
    _ = lexer;
    _ = parser;
    _ = ast;
    _ = check;
    _ = @import("eval.zig");
    _ = @import("compile.zig");
    _ = @import("vm.zig");
}
