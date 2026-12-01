//! Engine.IO v4, the lower layer of Socket.IO, over a WebSocket: an open packet, a heartbeat, and message packets.
//! Every Engine.IO packet is one WebSocket text frame: a type digit, then its data.
//!
//!     0{"sid":"...","upgrades":[],"pingInterval":25000,...}    open (server, first)
//!     2 / 3                                                     ping (server) / pong (client)
//!     4<data>                                                   a message, either way

const std = @import("std");
const ws = @import("../ws.zig");

// #region packet
pub const PacketType = enum(u8) { open = '0', close = '1', ping = '2', pong = '3', message = '4' };

pub const Options = struct {
    ping_interval: std.Io.Duration = .fromSeconds(25),
    ping_timeout: std.Io.Duration = .fromSeconds(20),
    max_payload: usize = 64 * 1024, // the biggest frame a client may send us
};
// #endregion packet

// #region conn
/// One client's Engine.IO connection.
pub const Conn = struct {
    io: std.Io,
    out: *std.Io.Writer,
    sid: [20]u8,
    /// Several tasks write to one connection (the heartbeat, replies, broadcasts): one at a time, whole frames.
    write_lock: std.Io.Mutex = .init,
    /// Set by the reading task when a pong comes in, checked by the heartbeat: two tasks, so an atomic.
    pong: std.atomic.Value(bool) = .init(false),
    /// For whoever handles messages: their own state for this connection.
    context: ?*anyopaque = null,

    /// Sends one packet, as one frame: the type digit, then `data`.
    pub fn send(conn: *Conn, kind: PacketType, data: []const u8) !void {
        try conn.write_lock.lock(conn.io);
        defer conn.write_lock.unlock(conn.io);
        try ws.writeHeader(conn.out, .text, 1 + data.len, false);
        try conn.out.writeByte(@backingInt(kind));
        try conn.out.writeAll(data);
        try conn.out.flush();
    }
};

/// Called with each message packet's data. It runs in the reading task: a slow handler holds up this client only.
pub const OnMessage = *const fn (conn: *Conn, data: []const u8) void;
// #endregion conn

// #region serve
/// Runs one connection, from the open packet until it ends: the client closes, stops answering pings, or sends what
/// isn't Engine.IO. Two tasks, reading and the heartbeat, race: whichever ends first ends the connection.
pub fn serve(io: std.Io, in: *std.Io.Reader, out: *std.Io.Writer, options: Options, on_message: OnMessage) !void {
    var conn: Conn = .{ .io = io, .out = out, .sid = newSid(io) };
    var open_buf: [160]u8 = undefined;
    try conn.send(.open, try std.fmt.bufPrint(&open_buf, "{{\"sid\":\"{s}\",\"upgrades\":[],\"pingInterval\":{d},\"pingTimeout\":{d},\"maxPayload\":{d}}}", .{
        conn.sid, options.ping_interval.toMilliseconds(), options.ping_timeout.toMilliseconds(), options.max_payload,
    }));
    const Ended = union(enum) { reading: anyerror!void, heartbeat: anyerror!void };
    var buf: [2]Ended = undefined;
    var race: std.Io.Select(Ended) = .init(io, &buf);
    defer while (race.cancel()) |_| {};
    try race.concurrent(.reading, readLoop, .{ &conn, in, options.max_payload, on_message });
    try race.concurrent(.heartbeat, heartbeat, .{ &conn, options });
    _ = try race.await();
}

/// A session id: 15 random bytes, as 20 characters of URL-safe base64.
fn newSid(io: std.Io) [20]u8 {
    var bytes: [15]u8 = undefined;
    io.random(&bytes);
    var sid: [20]u8 = undefined;
    _ = std.base64.url_safe_no_pad.Encoder.encode(&sid, &bytes);
    return sid;
}
// #endregion serve

// #region read
fn readLoop(conn: *Conn, in: *std.Io.Reader, max_payload: usize, on_message: OnMessage) anyerror!void {
    const buf = try std.heap.page_allocator.alloc(u8, max_payload); // the largest frame we accept, once per connection
    defer std.heap.page_allocator.free(buf);
    while (true) {
        const frame = try ws.readFrame(in, buf);
        if (!frame.fin) return error.Fragmented; // clients send each packet whole; this server doesn't join pieces
        switch (frame.opcode) {
            .close => return,
            .text => {
                if (frame.payload.len == 0) return error.EmptyPacket;
                const data = frame.payload[1..];
                switch (frame.payload[0]) {
                    '3' => conn.pong.store(true, .release),
                    '4' => on_message(conn, data),
                    '1' => return, // the client is closing
                    else => return error.BadPacket,
                }
            },
            .ping, .pong => {}, // WebSocket's own heartbeat: browsers don't send it, and Engine.IO has its own
            else => return error.BadPacket, // binary frames aren't part of this server
        }
    }
}
// #endregion read

// #region heartbeat
/// Every `ping_interval`, a ping; if no pong within `ping_timeout`, the client is gone.
fn heartbeat(conn: *Conn, options: Options) anyerror!void {
    while (true) {
        try conn.io.sleep(options.ping_interval, .awake);
        conn.pong.store(false, .release);
        try conn.send(.ping, "");
        try conn.io.sleep(options.ping_timeout, .awake);
        if (!conn.pong.load(.acquire)) return error.PingTimeout;
    }
}
// #endregion heartbeat
