//! RESP, the protocol Redis clients speak: commands in, replies out.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Reader = std.Io.Reader;
const Writer = std.Io.Writer;

// #region limits
/// The largest a client may send, as Redis allows: checked before anything is allocated for it.
pub const max_bulk = 512 * 1024 * 1024; // one argument
pub const max_args = 1024 * 1024; // arguments in one command
// #endregion limits

/// Reads commands from one client. A command is its arguments: `SET colour blue` is three.
pub const Parser = struct {
    in: *Reader,
    /// After `error.Protocol`: what was wrong, in Redis's words, for the error reply.
    problem: []const u8 = "",
    got: [1]u8 = undefined,

    // #region next
    /// The next command, its arguments in `arena`; null when the client has closed the connection between commands.
    pub fn next(p: *Parser, arena: Allocator) !?[]const []const u8 {
        while (true) {
            const line = try p.nextLine() orelse return null;
            if (line.len == 0) continue; // an empty line: nothing to do (as Redis)
            if (line[0] != '*') return try inline_(arena, line);
            const n = std.fmt.parseInt(i64, line[1..], 10) catch return p.fail("invalid multibulk length");
            if (n > max_args) return p.fail("invalid multibulk length");
            if (n <= 0) continue; // `*0` and `*-1`: no command (as Redis)
            const args = try arena.alloc([]const u8, @intCast(n)); // at most 1M slices, after the check above
            for (args) |*arg| arg.* = try p.bulk(arena);
            return args;
        }
    }
    // #endregion next

    // #region bulk
    /// One argument: `$<length>\r\n`, that many bytes, `\r\n`.
    fn bulk(p: *Parser, arena: Allocator) ![]const u8 {
        const line = try p.nextLine() orelse return error.EndOfStream;
        if (line.len == 0 or line[0] != '$') {
            p.got = .{if (line.len == 0) '\r' else line[0]};
            p.problem = "expected '$', got '";
            return error.Protocol;
        }
        const len = std.fmt.parseInt(i64, line[1..], 10) catch return p.fail("invalid bulk length");
        if (len < 0 or len > max_bulk) return p.fail("invalid bulk length");
        // Read in pieces, growing as the bytes arrive: a client that announces 512 MB and sends nothing gets 64 KB.
        var bytes: std.ArrayList(u8) = .empty;
        var left: usize = @intCast(len);
        while (left > 0) {
            const piece = try bytes.addManyAsSlice(arena, @min(left, 64 * 1024));
            try p.in.readSliceAll(piece);
            left -= piece.len;
        }
        try p.in.discardAll(2); // the \r\n after it (not checked, as Redis doesn't)
        return bytes.items;
    }
    // #endregion bulk

    /// A line without its \r\n, or null at the end of the stream. Valid until the next read.
    fn nextLine(p: *Parser) !?[]const u8 {
        const raw = p.in.takeDelimiter('\n') catch |e| return if (e == error.StreamTooLong) p.fail("too big inline request") else e;
        const l = raw orelse return null;
        return if (l.len > 0 and l[l.len - 1] == '\r') l[0 .. l.len - 1] else l;
    }

    fn fail(p: *Parser, problem: []const u8) error{Protocol} {
        p.problem = problem;
        return error.Protocol;
    }

    /// The error reply for the last `error.Protocol`.
    pub fn writeProblem(p: *const Parser, w: *Writer) !void {
        if (std.mem.endsWith(u8, p.problem, "got '")) {
            try w.print("-ERR Protocol error: {s}{c}'\r\n", .{ p.problem, p.got[0] });
        } else try w.print("-ERR Protocol error: {s}\r\n", .{p.problem});
    }
};

/// An inline command, as typed into telnet: words split by spaces (copied: the line is the reader's buffer).
fn inline_(arena: Allocator, line: []const u8) ![]const []const u8 {
    var args: std.ArrayList([]const u8) = .empty;
    var words = std.mem.tokenizeScalar(u8, line, ' ');
    while (words.next()) |word| try args.append(arena, try arena.dupe(u8, word));
    return args.items;
}

// #region replies
pub fn simple(w: *Writer, text: []const u8) !void {
    try w.print("+{s}\r\n", .{text});
}

pub fn err(w: *Writer, text: []const u8) !void {
    try w.print("-{s}\r\n", .{text});
}

pub fn int(w: *Writer, n: i64) !void {
    try w.print(":{d}\r\n", .{n});
}

/// A bulk string, or null as Redis's "nil".
pub fn bulk(w: *Writer, bytes: ?[]const u8) !void {
    const b = bytes orelse return w.writeAll("$-1\r\n");
    try w.print("${d}\r\n{s}\r\n", .{ b.len, b });
}

pub fn array(w: *Writer, len: usize) !void {
    try w.print("*{d}\r\n", .{len});
}
// #endregion replies

fn parseAll(bytes: []const u8, arena: Allocator) ![]const []const []const u8 {
    var in: Reader = .fixed(bytes);
    var p: Parser = .{ .in = &in };
    var commands: std.ArrayList([]const []const u8) = .empty;
    while (try p.next(arena)) |c| try commands.append(arena, c);
    return commands.items;
}

test "the bytes redis-cli sends" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const commands = try parseAll("*3\r\n$3\r\nSET\r\n$6\r\ncolour\r\n$4\r\nblue\r\n*2\r\n$3\r\nGET\r\n$6\r\ncolour\r\n", arena.allocator());
    try std.testing.expectEqual(@as(usize, 2), commands.len);
    try std.testing.expectEqualStrings("SET", commands[0][0]);
    try std.testing.expectEqualStrings("blue", commands[0][2]);
    try std.testing.expectEqualStrings("colour", commands[1][1]);
}

test "inline commands, empty lines and empty arrays, as Redis treats them" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const commands = try parseAll("PING\r\n\r\n*0\r\n*-1\r\nSET a  1\n", arena.allocator());
    try std.testing.expectEqual(@as(usize, 2), commands.len);
    try std.testing.expectEqualStrings("PING", commands[0][0]);
    try std.testing.expectEqual(@as(usize, 3), commands[1].len);
    try std.testing.expectEqualStrings("1", commands[1][2]);
}

test "replies, byte for byte as Redis sends them" {
    var out: Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try simple(&out.writer, "OK");
    try bulk(&out.writer, "blue");
    try bulk(&out.writer, null);
    try int(&out.writer, 1);
    try err(&out.writer, "ERR value is not an integer or out of range");
    try std.testing.expectEqualStrings("+OK\r\n$4\r\nblue\r\n$-1\r\n:1\r\n-ERR value is not an integer or out of range\r\n", out.written());
}

test "protocol errors, in Redis's words" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const cases = [_]struct { []const u8, []const u8 }{
        .{ "*1\r\n$-5\r\n", "-ERR Protocol error: invalid bulk length\r\n" },
        .{ "*1\r\n$600000000\r\n", "-ERR Protocol error: invalid bulk length\r\n" },
        .{ "*1\r\n:5\r\n", "-ERR Protocol error: expected '$', got ':'\r\n" },
        .{ "*abc\r\n", "-ERR Protocol error: invalid multibulk length\r\n" },
        .{ "*2000000\r\n", "-ERR Protocol error: invalid multibulk length\r\n" },
    };
    for (cases) |c| {
        var in: Reader = .fixed(c[0]);
        var p: Parser = .{ .in = &in };
        try std.testing.expectError(error.Protocol, p.next(arena.allocator()));
        var out: Writer.Allocating = .init(std.testing.allocator);
        defer out.deinit();
        try p.writeProblem(&out.writer);
        try std.testing.expectEqualStrings(c[1], out.written());
    }
}

// #region fuzz
test "random and damaged input: an error or a command, never a crash" {
    var prng: std.Random.DefaultPrng = .init(42);
    const r = prng.random();
    const good = "*3\r\n$3\r\nSET\r\n$6\r\ncolour\r\n$4\r\nblue\r\n";
    var bytes: [64]u8 = undefined;
    for (0..20_000) |i| {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const input = if (i % 2 == 0) blk: { // a real command with a few bytes changed
            @memcpy(bytes[0..good.len], good);
            for (0..r.uintAtMost(u8, 4)) |_| bytes[r.uintLessThan(usize, good.len)] = r.int(u8);
            break :blk bytes[0..good.len];
        } else blk: { // or noise
            r.bytes(bytes[0..r.uintAtMost(usize, bytes.len)]);
            break :blk bytes[0..r.uintAtMost(usize, bytes.len)];
        };
        _ = parseAll(input, arena.allocator()) catch |e| switch (e) {
            error.Protocol, error.EndOfStream => {},
            else => return e,
        };
    }
}
// #endregion fuzz
