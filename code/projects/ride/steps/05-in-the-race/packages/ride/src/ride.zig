//! ride, embedded: what a program needs to run riders' tactics written as scripts. Load once (parse, check,
//! compile), then decide as often as the race asks.

const std = @import("std");
const check = @import("check.zig");
const compile = @import("compile.zig");
const vm = @import("vm.zig");
pub const Position = @import("lexer.zig").Position;
pub const value = @import("value.zig");

// #region api
/// A rider's tactics, checked and compiled: deciding can't fail.
pub const Tactics = struct {
    code: compile.Code,

    pub fn decide(t: *const Tactics, inputs: value.Inputs) value.Plan {
        return vm.run(t.code, inputs);
    }
};

/// Why a script couldn't be loaded, and where.
pub const Problem = struct { message: []const u8 = "", at: Position = .{} };

/// Parses, checks and compiles a script. Everything it makes lives in `arena`, as long as the tactics are used.
pub fn load(arena: std.mem.Allocator, text: []const u8, problem: *Problem) !Tactics {
    const script = try check.checkText(arena, text, &problem.message, &problem.at);
    var c: compile.Compiler = .{ .arena = arena, .script = script };
    return .{ .code = try c.compile() };
}
/// A problem as Zig and Python show theirs: where, what, the line itself, and a caret under the place.
pub fn writeProblem(w: *std.Io.Writer, path: []const u8, text: []const u8, problem: Problem) !void {
    try w.print("{s}:{d}:{d}: error: {s}\n", .{ path, problem.at.line, problem.at.column, problem.message });
    var lines = std.mem.splitScalar(u8, text, '\n');
    var n: u32 = 1;
    while (lines.next()) |line| : (n += 1) if (n == problem.at.line) {
        try w.print("    {s}\n    ", .{line});
        try w.splatByteAll(' ', problem.at.column - 1);
        try w.writeAll("^\n");
        return;
    };
}
// #endregion api

test {
    _ = @import("lexer.zig");
    _ = @import("parser.zig");
    _ = check;
    _ = @import("eval.zig");
    _ = compile;
    _ = vm;
}
