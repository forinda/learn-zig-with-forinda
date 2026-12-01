//! zedis: a server that speaks Redis's protocol, so redis-cli can talk to it.
//!
//!     zig build run -- --port 6380
//!     redis-cli -p 6380 PING

const std = @import("std");
const net = std.Io.net;
const resp = @import("resp.zig");

const usage =
    \\usage: zedis --port <port>
    \\  6379 is Redis's own port; to run beside a real Redis, try 6380.
    \\
;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [256]u8 = undefined;
    var stderr: std.Io.File.Writer = .init(.stderr(), io, &buffer);
    const log = &stderr.interface;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &.{});
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 3 or !std.mem.eql(u8, args[1], "--port")) return stdout.interface.writeAll(usage);
    const port = std.fmt.parseInt(u16, args[2], 10) catch return stdout.interface.writeAll(usage);

    // Only this computer can connect: a database open to the network is a decision, not a default.
    var server = try (try net.IpAddress.parse("127.0.0.1", port)).listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    try log.print("zedis listening on 127.0.0.1:{d}\n", .{port});
    try log.flush();
    try serve(io, init.gpa, &server);
}

// #region serve
/// Accepts clients until cancelled, each served by a task of its own.
fn serve(io: std.Io, gpa: std.mem.Allocator, server: *net.Server) !void {
    var clients: std.Io.Group = .init;
    defer clients.cancel(io);
    while (true) {
        const stream = try server.accept(io);
        clients.concurrent(io, serveClient, .{ io, gpa, stream }) catch stream.close(io);
    }
}
// #endregion serve

// #region client
/// One client, from connecting to leaving: read a command, answer it, again. Errors end this connection only.
fn serveClient(io: std.Io, gpa: std.mem.Allocator, stream: net.Stream) void {
    defer stream.close(io);
    var read_buf: [64 * 1024]u8 = undefined; // also the longest inline command, as in Redis
    var write_buf: [16 * 1024]u8 = undefined;
    var reader = stream.reader(io, &read_buf);
    var writer = stream.writer(io, &write_buf);
    const out = &writer.interface;
    var parser: resp.Parser = .{ .in = &reader.interface };
    var arena: std.heap.ArenaAllocator = .init(gpa); // one command's arguments, freed before the next
    defer arena.deinit();
    while (true) {
        _ = arena.reset(.retain_capacity);
        const args = parser.next(arena.allocator()) catch |err| {
            if (err == error.Protocol) parser.writeProblem(out) catch {};
            out.flush() catch {};
            return; // a protocol error closes the connection, as in Redis; anything else, it's already broken
        } orelse return;
        run(out, args) catch return;
        out.flush() catch return;
    }
}
// #endregion client

// #region run
/// Answers one command. Names are matched without regard to case: `ping`, `PING` and `Ping` are one command.
fn run(out: *std.Io.Writer, args: []const []const u8) !void {
    const name = args[0];
    if (std.ascii.eqlIgnoreCase(name, "PING")) {
        if (args.len > 2) return wrongArgs(out, "ping");
        return if (args.len == 2) resp.bulk(out, args[1]) else resp.simple(out, "PONG");
    }
    if (std.ascii.eqlIgnoreCase(name, "ECHO")) {
        if (args.len != 2) return wrongArgs(out, "echo");
        return resp.bulk(out, args[1]);
    }
    try out.print("-ERR unknown command `{s}`, with args beginning with: ", .{name});
    for (args[1..]) |arg| try out.print("`{s}`, ", .{arg});
    try out.writeAll("\r\n");
}
// #endregion run

fn wrongArgs(out: *std.Io.Writer, command: []const u8) !void {
    try out.print("-ERR wrong number of arguments for '{s}' command\r\n", .{command});
}

test {
    _ = resp;
}

/// A client for the tests: sends raw bytes, reads raw replies (CI has no redis-cli).
const TestClient = struct {
    stream: net.Stream,
    rbuf: [4096]u8 = undefined,
    wbuf: [4096]u8 = undefined,
    r: net.Stream.Reader = undefined,
    w: net.Stream.Writer = undefined,

    fn connect(c: *TestClient, port: u16) !void {
        const io = std.testing.io;
        c.stream = try (try net.IpAddress.parse("127.0.0.1", port)).connect(io, .{ .mode = .stream });
        c.r = c.stream.reader(io, &c.rbuf);
        c.w = c.stream.writer(io, &c.wbuf);
    }

    /// Sends `bytes` and returns exactly `want.len` bytes of reply, to compare with `want`.
    fn ask(c: *TestClient, bytes: []const u8, want: []const u8) !void {
        try c.w.interface.writeAll(bytes);
        try c.w.interface.flush();
        try std.testing.expectEqualStrings(want, try c.r.interface.take(want.len));
    }
};

test "redis-cli's bytes over a real connection, and two clients at once" {
    const io = std.testing.io;
    var server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    var serving = try io.concurrent(serve, .{ io, std.testing.allocator, &server });
    defer serving.cancel(io) catch {};
    const port = server.socket.address.getPort();
    var a: TestClient = .{ .stream = undefined };
    try a.connect(port);
    defer a.stream.close(io);
    var b: TestClient = .{ .stream = undefined };
    try b.connect(port);
    defer b.stream.close(io);
    try b.ask("*1\r\n$4\r\nPING\r\n", "+PONG\r\n");
    try a.ask("*2\r\n$4\r\nping\r\n$2\r\nhi\r\n", "$2\r\nhi\r\n");
    try a.ask("ECHO\r\n", "-ERR wrong number of arguments for 'echo' command\r\n");
    try a.ask("*2\r\n$3\r\nFOO\r\n$3\r\nbar\r\n", "-ERR unknown command `FOO`, with args beginning with: `bar`, \r\n");
    try b.ask("*1\r\n$-5\r\n", "-ERR Protocol error: invalid bulk length\r\n");
    try std.testing.expectError(error.EndOfStream, b.r.interface.takeByte()); // and b's connection was closed
    try a.ask("PING\r\n", "+PONG\r\n"); // a is fine
}
