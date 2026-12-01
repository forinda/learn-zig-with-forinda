//! ride: a small language for computer riders' tactics, and its interpreter.
//!
//!     zig build run -- check riders/default.ride
//!     zig build run -- tree riders/default.ride

const std = @import("std");
const lexer = @import("lexer.zig");
const ast = @import("ast.zig");
const parser = @import("parser.zig");

const usage =
    \\usage: ride tokens|check|tree <file.ride>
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
    if (args.len != 3) return out.writeAll(usage);
    const command = std.meta.stringToEnum(enum { tokens, check, tree }, args[1]) orelse return out.writeAll(usage);
    const path = args[2];
    const text = try std.Io.Dir.cwd().readFileAlloc(io, path, arena, .limited(1024 * 1024));

    if (command == .tokens) return tokens(out, path, text);
    var problem: []const u8 = "";
    var at: lexer.Position = .{};
    const script = parser.parse(arena, text, &problem, &at) catch |err| switch (err) {
        error.OutOfMemory => return err,
        else => return report(out, path, text, at, problem),
    };
    switch (command) {
        .check => try out.print("{s}: ok, {d} statements\n", .{ path, script.body.len }),
        .tree => try ast.print(out, script, script.body, 0),
        .tokens => unreachable,
    }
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
}
