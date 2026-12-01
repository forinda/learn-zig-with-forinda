//! ride: a small language for computer riders' tactics, and its interpreter.
//!
//!     zig build run -- tokens riders/default.ride

const std = @import("std");
const lexer = @import("lexer.zig");

const usage =
    \\usage: ride tokens <file.ride>
    \\
;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 3 or !std.mem.eql(u8, args[1], "tokens")) return out.writeAll(usage);
    const path = args[2];
    const text = try std.Io.Dir.cwd().readFileAlloc(io, path, init.arena.allocator(), .limited(1024 * 1024));

    // #region tokens
    var l: lexer.Lexer = .init(text);
    while (true) {
        const t = l.next() catch |err| {
            try out.print("{s}:{d}:{d}: error: {s}\n", .{ path, l.at.line, l.at.column, lexer.describe(err) });
            return;
        };
        const shown = if (t.kind == .newline) "" else t.text; // a newline's text is the line break itself
        try out.print("{d}:{d} {s} {s}\n", .{ t.at.line, t.at.column, @tagName(t.kind), shown });
        if (t.kind == .end) break;
    }
    // #endregion tokens
}

test {
    _ = lexer;
}
