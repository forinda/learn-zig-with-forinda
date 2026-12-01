//! The results board: a server other programs connect to over TCP, to ask about results.
//!
//!     zig build board -- --port 7171 --db tour.db

const std = @import("std");
const net = std.Io.net;
const results = @import("sim").results;
const protocol = @import("protocol.zig");

// #region main
pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var stderr_buf: [256]u8 = undefined;
    var stderr: std.Io.File.Writer = .init(.stderr(), io, &stderr_buf);
    const log = &stderr.interface;

    const options = parseArgs(try init.minimal.args.toSlice(init.arena.allocator())) catch {
        try log.writeAll("usage: board [--port N] [--db FILE]\n");
        return log.flush();
    };
    var db = try results.open(options.db);
    defer results.close(&db);

    // Only this computer can connect (127.0.0.1): a server open to the network is a decision, not a default.
    const address = try net.IpAddress.parse("127.0.0.1", options.port);
    var server = try address.listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    try log.print("board listening on 127.0.0.1:{d}\n", .{options.port});
    try log.flush();

    while (true) {
        const stream = try server.accept(io); // waits for a client to connect
        serveClient(io, init.gpa, db, stream); // one at a time, for now
    }
}
// #endregion main

const Options = struct { port: u16 = 7171, db: [:0]const u8 = "tour.db" };

fn parseArgs(args: []const [:0]const u8) !Options {
    var options: Options = .{};
    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        if (i + 1 >= args.len) return error.Usage;
        if (std.mem.eql(u8, args[i], "--port")) {
            options.port = try std.fmt.parseInt(u16, args[i + 1], 10);
        } else if (std.mem.eql(u8, args[i], "--db")) {
            options.db = args[i + 1];
        } else return error.Usage;
        i += 1;
    }
    return options;
}

// #region client
const greeting = "tour board: one command per line; try help\n";

/// One client, from connecting to leaving. Errors end this connection only: the server carries on.
pub fn serveClient(io: std.Io, gpa: std.mem.Allocator, db: results.Db, stream: net.Stream) void {
    defer stream.close(io);
    var read_buf: [256]u8 = undefined; // also the longest line a client may send
    var write_buf: [1024]u8 = undefined;
    var reader = stream.reader(io, &read_buf);
    var writer = stream.writer(io, &write_buf);
    const in = &reader.interface;
    const out = &writer.interface;
    out.writeAll(greeting) catch return;
    out.flush() catch return;
    while (true) {
        const raw = in.takeDelimiter('\n') catch |e| switch (e) {
            error.StreamTooLong => { // longer than the buffer: refuse it rather than grow without limit
                out.writeAll("error: line too long\n") catch {};
                out.flush() catch {};
                return;
            },
            else => return, // the connection broke
        } orelse return; // the client closed the connection
        const line = std.mem.trimEnd(u8, raw, "\r");
        const next = protocol.handleLine(gpa, db, line, out) catch |e| blk: {
            out.print("error: {s}\n", .{@errorName(e)}) catch return;
            break :blk .more;
        };
        out.flush() catch return;
        if (next == .quit) return;
    }
}
// #endregion client

test {
    _ = protocol;
}

// #region tests
/// A test client: connects, then sends lines and reads replies.
const TestClient = struct {
    stream: net.Stream,
    r: net.Stream.Reader,
    w: net.Stream.Writer,
    rbuf: [512]u8 = undefined,
    wbuf: [512]u8 = undefined,

    fn line(c: *TestClient) ![]const u8 {
        return (try c.r.interface.takeDelimiter('\n')) orelse error.EndOfStream;
    }
    fn send(c: *TestClient, text: []const u8) !void {
        try c.w.interface.writeAll(text);
        try c.w.interface.flush();
    }
};

test "a client connects, asks, and is answered over a real connection" {
    const io = std.testing.io;
    var db = try results.open(":memory:");
    defer results.close(&db);
    try results.add(db, .{ .race = 1, .course = "Compile Pass", .rider = "Heap", .time_s = 1270 });
    var server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    var serving = try io.concurrent(serveOne, .{ io, &server, db }); // the server side, running alongside the test
    defer serving.cancel(io) catch {};
    const port = server.socket.address.getPort(); // port 0: the system picked a free one
    var client: TestClient = .{ .stream = try (try net.IpAddress.parse("127.0.0.1", port)).connect(io, .{ .mode = .stream }), .r = undefined, .w = undefined };
    defer client.stream.close(io);
    client.r = client.stream.reader(io, &client.rbuf);
    client.w = client.stream.writer(io, &client.wbuf);
    try std.testing.expectEqualStrings(greeting[0 .. greeting.len - 1], try client.line());
    try client.send("wins\r\n"); // a line ending from Windows, or from telnet, is fine too
    try std.testing.expectEqualStrings("Heap 1", try client.line());
    try std.testing.expectEqualStrings(".", try client.line());
    try client.send("quit\n");
    try std.testing.expectEqualStrings("bye", try client.line());
}

fn serveOne(io: std.Io, server: *net.Server, db: results.Db) !void {
    serveClient(io, std.testing.allocator, db, try server.accept(io));
}
// #endregion tests
