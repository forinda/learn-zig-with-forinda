//! The results board: a server other programs connect to over TCP, to ask about results.
//!
//!     zig build board -- --port 7171 --db tour.db

const std = @import("std");
const net = std.Io.net;
const results = @import("sim").results;
const protocol = @import("protocol.zig");
const web = @import("web.zig");
const ws = @import("ws.zig");
const engine = @import("sio/engine.zig");
const Hub = @import("sio/hub.zig").Hub;
const events = @import("events.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var stderr_buf: [256]u8 = undefined;
    var stderr: std.Io.File.Writer = .init(.stderr(), io, &stderr_buf);
    const log = &stderr.interface;

    const options = parseArgs(try init.minimal.args.toSlice(init.arena.allocator())) catch {
        try log.writeAll("usage: board [--port N] [--http-port N] [--db FILE]\n");
        return log.flush();
    };
    var shared: Shared = .{ .db = try results.open(options.db), .hub = .init(init.gpa, io) };
    defer results.close(&shared.db);
    defer shared.hub.deinit();
    defer shared.races.cancel(io); // first, on the way out: races use the hub
    try shared.races.concurrent(io, events.watchResults, .{&shared});

    // Only this computer can connect (127.0.0.1): a server open to the network is a decision, not a default.
    // Two sockets: the line protocol, and HTTP for browsers. Each has its own accept loop, the web one as a task of
    // its own, so both serve at once.
    var lines = try (try net.IpAddress.parse("127.0.0.1", options.port)).listen(io, .{ .reuse_address = true });
    defer lines.deinit(io);
    var http = try (try net.IpAddress.parse("127.0.0.1", options.http_port)).listen(io, .{ .reuse_address = true });
    defer http.deinit(io);
    try log.print("board listening on 127.0.0.1:{d} (lines) and http://127.0.0.1:{d}/\n", .{ options.port, options.http_port });
    try log.flush();
    var serving_web = try io.concurrent(serve, .{ io, init.gpa, &http, &shared, .fromSeconds(30), .http });
    defer serving_web.cancel(io) catch {};
    try serve(io, init.gpa, &lines, &shared, .fromSeconds(30), .lines);
}

/// What every client's task shares: the database, and the mutex that lets one task use it at a time.
pub const Shared = struct {
    db: results.Db,
    mutex: std.Io.Mutex = .init,
    /// How long a second of a live race lasts: 100 ms, ten times faster than real (the tests use 1 ms).
    tick: std.Io.Duration = .fromMilliseconds(100),
    /// Engine.IO's heartbeat (the tests use a fast one).
    engine: engine.Options = .{},
    /// Socket.IO rooms, and the races running in them (one task each, in `races`).
    hub: Hub,
    races: std.Io.Group = .init,
    races_lock: std.Io.Mutex = .init, // adding to `races` from many sockets' tasks: one at a time
    /// How often the leaderboard is checked for new results.
    results_every: std.Io.Duration = .fromSeconds(2),
};

/// Accepts clients until cancelled, each served by its own task in `clients`. Cancelling this cancels them all: the
/// group is cancelled on the way out, whichever way that is.
/// Which protocol a listening socket speaks.
pub const Kind = enum { lines, http };

pub fn serve(io: std.Io, gpa: std.mem.Allocator, server: *net.Server, shared: *Shared, idle: std.Io.Duration, kind: Kind) net.Server.AcceptError!void {
    var clients: std.Io.Group = .init;
    defer clients.cancel(io);
    while (true) {
        const stream = try server.accept(io); // error.Canceled when the server is being stopped
        const started = switch (kind) { // each connection's task, by the protocol this socket speaks
            .lines => clients.concurrent(io, serveClient, .{ io, gpa, shared, stream, idle }),
            .http => clients.concurrent(io, web.serveHttp, .{ io, gpa, shared, stream, idle }),
        };
        started catch {
            stream.close(io); // no room for another task: turn this client away rather than stop serving
        };
    }
}

const Options = struct { port: u16 = 7171, http_port: u16 = 8080, db: [:0]const u8 = "tour.db" };

fn parseArgs(args: []const [:0]const u8) !Options {
    var options: Options = .{};
    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        if (i + 1 >= args.len) return error.Usage;
        if (std.mem.eql(u8, args[i], "--port")) {
            options.port = try std.fmt.parseInt(u16, args[i + 1], 10);
        } else if (std.mem.eql(u8, args[i], "--http-port")) {
            options.http_port = try std.fmt.parseInt(u16, args[i + 1], 10);
        } else if (std.mem.eql(u8, args[i], "--db")) {
            options.db = args[i + 1];
        } else return error.Usage;
        i += 1;
    }
    return options;
}

const greeting = "tour board: one command per line; try help\n";

/// One client, from connecting to leaving. Errors end this connection only: the server carries on.
pub fn serveClient(io: std.Io, gpa: std.mem.Allocator, shared: *Shared, stream: net.Stream, idle: std.Io.Duration) void {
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
        const raw = nextLine(io, in, idle) catch |e| {
            out.writeAll(switch (e) {
                error.Idle => "bye: idle for too long\n",
                error.StreamTooLong => "error: line too long\n", // longer than the buffer: refused, not grown
                else => return, // the connection broke, or the server is stopping
            }) catch {};
            out.flush() catch {};
            return;
        } orelse return; // the client closed the connection
        const line = std.mem.trimEnd(u8, raw, "\r");
        // One task at a time in the database: Io.Threaded runs clients on threads, and SQLite was built without
        // locks of its own (THREADSAFE=0). Lock, use it, unlock, whatever happens in between.
        shared.mutex.lock(io) catch return; // error.Canceled: the server is stopping
        const next = protocol.handleLine(gpa, shared.db, line, out) catch |e| blk: {
            out.print("error: {s}\n", .{@errorName(e)}) catch {};
            break :blk .more;
        };
        shared.mutex.unlock(io);
        out.flush() catch return;
        if (next == .quit) return;
    }
}

/// The next line from the client, or error.Idle if none comes within `idle`. Two tasks race, reading and sleeping, and
/// whichever finishes first wins; the other is cancelled.
fn nextLine(io: std.Io, in: *std.Io.Reader, idle: std.Io.Duration) !?[]u8 {
    const Race = union(enum) {
        line: error{ ReadFailed, StreamTooLong }!?[]u8,
        timeout: std.Io.Cancelable!void,
    };
    var buf: [2]Race = undefined;
    var race: std.Io.Select(Race) = .init(io, &buf);
    defer while (race.cancel()) |_| {}; // cancel whichever is still running, and wait for it to finish
    try race.concurrent(.line, std.Io.Reader.takeDelimiter, .{ in, '\n' });
    try race.concurrent(.timeout, std.Io.sleep, .{ io, idle, .awake });
    return switch (try race.await()) {
        .line => |line| line,
        .timeout => error.Idle,
    };
}

test {
    _ = protocol;
    _ = @import("http.zig");
    _ = web;
    _ = ws;
    _ = engine;
    _ = @import("sio/packet.zig");
    _ = @import("sio/socket.zig");
    _ = @import("events.zig");
    _ = @import("sio/hub.zig");
}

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

/// The server on port 0 with one result in its database, serving in the background until `stop`.
const TestServer = struct {
    server: net.Server,
    shared: Shared,
    serving: std.Io.Future(net.Server.AcceptError!void),
    web_server: net.Server,
    web_serving: std.Io.Future(net.Server.AcceptError!void),

    /// Sends a raw HTTP request to the web port and returns the whole response (the server closes after it).
    fn get(t: *TestServer, arena: std.mem.Allocator, request: []const u8) ![]u8 {
        const io = std.testing.io;
        const stream = try (try net.IpAddress.parse("127.0.0.1", t.web_server.socket.address.getPort())).connect(io, .{ .mode = .stream });
        defer stream.close(io);
        var wbuf: [512]u8 = undefined;
        var w = stream.writer(io, &wbuf);
        try w.interface.writeAll(request);
        try w.interface.flush();
        var rbuf: [4096]u8 = undefined;
        var r = stream.reader(io, &rbuf);
        return r.interface.allocRemaining(arena, .limited(1 << 20));
    }

    fn start(t: *TestServer, idle: std.Io.Duration) !void {
        const io = std.testing.io;
        t.shared = .{
            .db = try results.open(":memory:"),
            .tick = .fromMilliseconds(1),
            .engine = .{ .ping_interval = .fromMilliseconds(50), .ping_timeout = .fromMilliseconds(100) },
            .hub = .init(std.testing.allocator, io),
            .results_every = .fromMilliseconds(20),
        };
        try results.add(t.shared.db, .{ .race = 1, .course = "Compile Pass", .rider = "Heap", .time_s = 1270 });
        try t.shared.races.concurrent(io, events.watchResults, .{&t.shared});
        t.server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
        t.serving = try io.concurrent(serve, .{ io, std.testing.allocator, &t.server, &t.shared, idle, .lines });
        t.web_server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
        t.web_serving = try io.concurrent(serve, .{ io, std.testing.allocator, &t.web_server, &t.shared, idle, .http });
    }
    fn stop(t: *TestServer) void {
        const io = std.testing.io;
        t.serving.cancel(io) catch {}; // cancels the accept loop and every client still connected
        t.web_serving.cancel(io) catch {};
        t.server.deinit(io);
        t.web_server.deinit(io);
        t.shared.races.cancel(io);
        t.shared.hub.deinit();
        results.close(&t.shared.db);
    }
    fn connect(t: *TestServer, client: *TestClient) !void {
        const io = std.testing.io;
        client.stream = try (try net.IpAddress.parse("127.0.0.1", t.server.socket.address.getPort())).connect(io, .{ .mode = .stream });
        client.r = client.stream.reader(io, &client.rbuf);
        client.w = client.stream.writer(io, &client.wbuf);
        _ = try client.line(); // the greeting
    }
};

test "a client connects, asks, and is answered over a real connection" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var client: TestClient = .{ .stream = undefined, .r = undefined, .w = undefined };
    try t.connect(&client);
    defer client.stream.close(std.testing.io);
    try client.send("wins\r\n"); // a line ending from Windows, or from telnet, is fine too
    try std.testing.expectEqualStrings("Heap 1", try client.line());
    try std.testing.expectEqualStrings(".", try client.line());
    try client.send("quit\n");
    try std.testing.expectEqualStrings("bye", try client.line());
}

test "two clients at once: the second is answered while the first is still connected" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var first: TestClient = .{ .stream = undefined, .r = undefined, .w = undefined };
    try t.connect(&first);
    defer first.stream.close(std.testing.io);
    var second: TestClient = .{ .stream = undefined, .r = undefined, .w = undefined };
    try t.connect(&second); // with one client at a time, this would wait for the first to leave
    defer second.stream.close(std.testing.io);
    try second.send("wins\n");
    try std.testing.expectEqualStrings("Heap 1", try second.line());
    try first.send("wins\n");
    try std.testing.expectEqualStrings("Heap 1", try first.line());
}

test "a client that says nothing is dropped after the idle time" {
    var t: TestServer = undefined;
    try t.start(.fromMilliseconds(200));
    defer t.stop();
    var client: TestClient = .{ .stream = undefined, .r = undefined, .w = undefined };
    try t.connect(&client);
    defer client.stream.close(std.testing.io);
    try std.testing.expectEqualStrings("bye: idle for too long", try client.line());
    try std.testing.expectError(error.EndOfStream, client.line()); // and the connection is closed
}

test "the web side: the page, the JSON, a page that isn't there, and a request that isn't HTTP" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    const page = try t.get(arena.allocator(), "GET / HTTP/1.1\r\nHost: board\r\nConnection: close\r\n\r\n");
    try std.testing.expect(std.mem.startsWith(u8, page, "HTTP/1.1 200 OK\r\n"));
    try std.testing.expect(std.mem.indexOf(u8, page, "<td>Heap</td>") != null);
    const json = try t.get(arena.allocator(), "GET /leaderboard.json HTTP/1.1\r\nConnection: close\r\n\r\n");
    try std.testing.expect(std.mem.endsWith(u8, json, "{\"wins\":[{\"rider\":\"Heap\",\"wins\":1}],\"courses\":[{\"course\":\"Compile Pass\",\"fastest\":[{\"rider\":\"Heap\",\"time_s\":1270}]}]}"));
    const missing = try t.get(arena.allocator(), "GET /nowhere HTTP/1.1\r\nConnection: close\r\n\r\n");
    try std.testing.expect(std.mem.startsWith(u8, missing, "HTTP/1.1 404 Not Found\r\n"));
    const garbage = try t.get(arena.allocator(), "HELLO\r\n\r\n");
    try std.testing.expect(std.mem.startsWith(u8, garbage, "HTTP/1.1 400 Bad Request\r\n"));
}

test "/live: the WebSocket handshake by hand, then the race, a frame a second" {
    const io = std.testing.io;
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    const stream = try (try net.IpAddress.parse("127.0.0.1", t.web_server.socket.address.getPort())).connect(io, .{ .mode = .stream });
    defer stream.close(io);
    var wbuf: [512]u8 = undefined;
    var w = stream.writer(io, &wbuf);
    try w.interface.writeAll("GET /live?seed=7 HTTP/1.1\r\nHost: board\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n" ++
        "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\n\r\n");
    try w.interface.flush();
    var rbuf: [4096]u8 = undefined;
    var r = stream.reader(io, &rbuf);
    const in = &r.interface;
    try std.testing.expectEqualStrings("HTTP/1.1 101 Switching Protocols\r", (try in.takeDelimiter('\n')).?);
    var accept_seen = false;
    while (true) { // the rest of the head, to the empty line
        const line = std.mem.trimEnd(u8, (try in.takeDelimiter('\n')).?, "\r");
        if (line.len == 0) break;
        if (std.mem.eql(u8, line, "Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=")) accept_seen = true;
    }
    try std.testing.expect(accept_seen);
    // Frames from the server: unmasked, so read by hand here (ws.readFrame is for a client's masked frames).
    const first = try in.takeByte();
    try std.testing.expectEqual(@as(u8, 0x81), first); // fin, text
    const len: usize = switch (try in.takeByte()) { // 8 riders' JSON is over 125 bytes: a u16 length follows
        126 => try in.takeInt(u16, .big),
        else => |short| short,
    };
    const payload = try in.take(len);
    try std.testing.expect(std.mem.startsWith(u8, payload, "{\"clock\":1,\"riders\":[{\"name\":\"A\",\"m\":"));
}

test "/live without the WebSocket headers is a bad request" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    const reply = try t.get(arena.allocator(), "GET /live HTTP/1.1\r\nConnection: close\r\n\r\n");
    try std.testing.expect(std.mem.startsWith(u8, reply, "HTTP/1.1 400 Bad Request\r\n"));
}

/// A test client for /socket.io: the WebSocket handshake, then masked text frames out and server frames in.
const TestSocket = struct {
    stream: net.Stream,
    r: net.Stream.Reader,
    w: net.Stream.Writer,
    rbuf: [4096]u8 = undefined,
    wbuf: [1024]u8 = undefined,

    fn open(s: *TestSocket, t: *TestServer, query: []const u8) !void {
        const io = std.testing.io;
        s.stream = try (try net.IpAddress.parse("127.0.0.1", t.web_server.socket.address.getPort())).connect(io, .{ .mode = .stream });
        s.r = s.stream.reader(io, &s.rbuf);
        s.w = s.stream.writer(io, &s.wbuf);
        try s.w.interface.print("GET /socket.io/?{s} HTTP/1.1\r\nHost: board\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n" ++
            "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\n\r\n", .{query});
        try s.w.interface.flush();
        const status = (try s.r.interface.takeDelimiter('\n')).?;
        if (!std.mem.startsWith(u8, status, "HTTP/1.1 101")) return error.NotUpgraded;
        while ((try s.r.interface.takeDelimiter('\n')).?.len > 1) {} // the rest of the head, to the "\r" line
    }
    /// The next frame's text, pings answered and skipped: a slow machine may see the heartbeat's ping first.
    fn next(s: *TestSocket, buf: []u8) ![]const u8 {
        while (true) {
            const text = try s.nextRaw(buf);
            if (!std.mem.eql(u8, text, "2")) return text;
            try s.send("3");
        }
    }
    /// The next frame's text, whatever it is, or error.Closed for a close frame (or the connection ending).
    fn nextRaw(s: *TestSocket, buf: []u8) ![]const u8 {
        const in = &s.r.interface;
        const b0 = in.takeByte() catch return error.Closed;
        const len: usize = switch (try in.takeByte()) {
            126 => try in.takeInt(u16, .big),
            else => |short| short,
        };
        const text = buf[0..len];
        try in.readSliceAll(text);
        if (b0 & 0x0f == 8) return error.Closed;
        return text;
    }
    fn send(s: *TestSocket, text: []const u8) !void {
        try ws.writeMaskedFrame(&s.w.interface, .text, text, .{ 1, 2, 3, 4 });
        try s.w.interface.flush();
    }
};

test "Engine.IO: the open packet" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var s: TestSocket = undefined;
    try s.open(&t, "EIO=4&transport=websocket");
    defer s.stream.close(std.testing.io);
    var buf: [512]u8 = undefined;
    const open_packet = try s.next(&buf);
    try std.testing.expect(std.mem.startsWith(u8, open_packet, "0{\"sid\":\""));
    try std.testing.expect(std.mem.indexOf(u8, open_packet, "\"upgrades\":[],\"pingInterval\":") != null);
}

test "Engine.IO: pings answered keep the connection; unanswered, it's closed" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var s: TestSocket = undefined;
    try s.open(&t, "EIO=4&transport=websocket");
    defer s.stream.close(std.testing.io);
    var buf: [512]u8 = undefined;
    _ = try s.next(&buf); // the open packet
    for (0..3) |_| {
        try std.testing.expectEqualStrings("2", try s.nextRaw(&buf)); // ping
        try s.send("3"); // pong
    }
    try std.testing.expectEqualStrings("2", try s.nextRaw(&buf)); // a ping we don't answer...
    try std.testing.expectError(error.Closed, s.nextRaw(&buf)); // ...and the server gives up on us
}

test "Engine.IO: only version 4 over WebSocket" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var s: TestSocket = undefined;
    try std.testing.expectError(error.NotUpgraded, s.open(&t, "EIO=3&transport=websocket"));
    s.stream.close(std.testing.io);
}

test "Socket.IO: connect, then ask with an acknowledgement" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var s: TestSocket = undefined;
    try s.open(&t, "EIO=4&transport=websocket");
    defer s.stream.close(std.testing.io);
    var buf: [512]u8 = undefined;
    _ = try s.next(&buf); // Engine.IO's open packet
    try s.send("40"); // Socket.IO: connect to "/"
    try std.testing.expect(std.mem.startsWith(u8, try s.next(&buf), "40{\"sid\":\""));
    try s.send("421[\"wins\"]"); // event "wins", acknowledgement id 1
    try std.testing.expectEqualStrings("431[[{\"rider\":\"Heap\",\"wins\":1}]]", try s.next(&buf));
    try s.send("422[\"top\",\"Compile Pass\"]");
    try std.testing.expectEqualStrings("432[[{\"rider\":\"Heap\",\"time_s\":1270}]]", try s.next(&buf));
}

/// Connects a TestSocket to Socket.IO and asks to watch `seed`'s race; returns once the acknowledgement is in.
fn watchRace(t: *TestServer, s: *TestSocket, buf: []u8) !void {
    try s.open(t, "EIO=4&transport=websocket");
    _ = try s.next(buf); // Engine.IO's open packet
    try s.send("40");
    _ = try s.next(buf); // connected
    try s.send("421[\"watch\",7]");
    while (true) { // ticks may come before the acknowledgement: the race is already running
        const text = try s.next(buf);
        if (std.mem.startsWith(u8, text, "431")) return std.testing.expectEqualStrings("431[{\"room\":\"race:7\",\"seed\":7}]", text);
    }
}

test "rooms: two viewers of one race get the same ticks; when both have gone, the room is too" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var first: TestSocket = undefined;
    var second: TestSocket = undefined;
    var buf1: [1024]u8 = undefined;
    var buf2: [1024]u8 = undefined;
    try watchRace(&t, &first, &buf1);
    try watchRace(&t, &second, &buf2);
    try std.testing.expectEqual(@as(usize, 1), t.shared.hub.roomCount()); // one race, two viewers
    const tick = try second.next(&buf2); // the second viewer's first tick...
    try std.testing.expect(std.mem.startsWith(u8, tick, "42[\"tick\",{\"clock\":"));
    while (!std.mem.eql(u8, try first.next(&buf1), tick)) {} // ...the first, there from the start, got it too
    first.stream.close(std.testing.io);
    try std.testing.expect(std.mem.startsWith(u8, try second.next(&buf2), "42[\"tick\""));
    second.stream.close(std.testing.io);
    for (0..100) |_| { // the server notices both have gone, and the room goes with them
        if (t.shared.hub.roomCount() == 0) break;
        try std.Io.sleep(std.testing.io, .fromMilliseconds(10), .awake);
    } else return error.RoomStillThere;
}

test "the leaderboard: follow gets it now, and again whenever the results change" {
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    var s: TestSocket = undefined;
    try s.open(&t, "EIO=4&transport=websocket");
    defer s.stream.close(std.testing.io);
    var buf: [1024]u8 = undefined;
    _ = try s.next(&buf);
    try s.send("40");
    _ = try s.next(&buf);
    try s.send("421[\"follow\"]");
    try std.testing.expectEqualStrings("431[{\"wins\":[{\"rider\":\"Heap\",\"wins\":1}],\"courses\":[{\"course\":\"Compile Pass\",\"fastest\":[{\"rider\":\"Heap\",\"time_s\":1270}]}]}]", try s.next(&buf));
    { // a race is won in the game: a new row
        try t.shared.mutex.lock(std.testing.io);
        defer t.shared.mutex.unlock(std.testing.io);
        try results.add(t.shared.db, .{ .race = 2, .course = "Compile Pass", .rider = "Flush", .time_s = 1250 });
    }
    const pushed = try s.next(&buf); // no question asked: the server pushes it
    try std.testing.expect(std.mem.startsWith(u8, pushed, "42[\"leaderboard\",{\"wins\":[{\"rider\":\"Flush\",\"wins\":1},{\"rider\":\"Heap\",\"wins\":1}]"));
}

test "the page uses the Socket.IO client" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var t: TestServer = undefined;
    try t.start(.fromSeconds(5));
    defer t.stop();
    const page = try t.get(arena.allocator(), "GET / HTTP/1.1\r\nConnection: close\r\n\r\n");
    try std.testing.expect(std.mem.indexOf(u8, page, "https://cdn.socket.io/4.8.1/socket.io.min.js") != null);
    try std.testing.expect(std.mem.indexOf(u8, page, "transports: [\"websocket\"]") != null);
}
