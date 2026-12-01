//! A Socket.IO connection: connecting to a namespace, emitting events, and events dispatched to handler functions,
//! chosen by name at compile time.

const std = @import("std");
const engine = @import("engine.zig");
const Packet = @import("packet.zig").Packet;

/// One client's Socket.IO connection, on top of its Engine.IO connection.
pub const Socket = struct {
    conn: *engine.Conn,
    gpa: std.mem.Allocator,
    sid: [20]u8,
    connected: bool = false,
    /// The application's own state (the board's Shared), for handlers to reach.
    app: ?*anyopaque = null,
    /// Memory for the event being handled: freed when its handler returns.
    arena: std.mem.Allocator = undefined,

    /// Sends an event: its name and any number of values, each written as JSON (`args` is a tuple, `.{ a, b }`).
    pub fn emit(socket: *Socket, event: []const u8, args: anytype) !void {
        const text = try eventText(socket.gpa, event, args);
        defer socket.gpa.free(text);
        try socket.conn.send(.message, text);
    }

    /// An event packet's text, `2["name",...]`, ready to send to one socket or many. The caller frees it.
    pub fn eventText(gpa: std.mem.Allocator, event: []const u8, args: anytype) ![]u8 {
        var text: std.Io.Writer.Allocating = .init(gpa);
        errdefer text.deinit();
        try text.writer.writeAll("2[");
        try std.json.Stringify.value(event, .{}, &text.writer);
        inline for (args) |arg| { // a tuple's length and types are known while compiling: one copy per value
            try text.writer.writeByte(',');
            try std.json.Stringify.value(arg, .{}, &text.writer);
        }
        try text.writer.writeByte(']');
        return text.toOwnedSlice();
    }

    /// One Socket.IO packet, as one Engine.IO message.
    pub fn send(socket: *Socket, packet: Packet) !void {
        var text: std.Io.Writer.Allocating = .init(socket.gpa);
        defer text.deinit();
        try packet.write(&text.writer);
        try socket.conn.send(.message, text.written());
    }
};

/// The Socket.IO side of a server whose events are the public functions of `Handlers`. A type function: called while
/// compiling, it returns a new type, with `Handlers`' functions built into its dispatch.
pub fn Server(comptime Handlers: type) type {
    return struct {
        /// Engine.IO's message callback (conn.context is the Socket). A bad packet or event is dropped; the
        /// connection stays.
        pub fn onMessage(conn: *engine.Conn, text: []const u8) void {
            const socket: *Socket = @ptrCast(@alignCast(conn.context.?));
            handle(socket, text) catch {};
        }

        pub fn handle(socket: *Socket, text: []const u8) !void {
            const packet = try Packet.parse(text);
            switch (packet.type) {
                .connect => {
                    if (!std.mem.eql(u8, packet.nsp, "/")) { // the only namespace this server has
                        return socket.send(.{ .type = .connect_error, .nsp = packet.nsp, .data = "{\"message\":\"Invalid namespace\"}" });
                    }
                    socket.connected = true;
                    var buf: [40]u8 = undefined;
                    try socket.send(.{ .type = .connect, .data = try std.fmt.bufPrint(&buf, "{{\"sid\":\"{s}\"}}", .{socket.sid}) });
                },
                .disconnect => socket.connected = false,
                .event => {
                    if (!socket.connected) return error.NotConnected;
                    try dispatch(socket, packet);
                },
                .ack, .connect_error => {}, // answers to questions this server never asks
            }
        }

        /// `["name", args...]`: finds the handler called `name` and calls it with the arguments.
        fn dispatch(socket: *Socket, packet: Packet) !void {
            var arena_state: std.heap.ArenaAllocator = .init(socket.gpa);
            defer arena_state.deinit();
            const arena = arena_state.allocator();
            const value = std.json.parseFromSliceLeaky(std.json.Value, arena, packet.data, .{}) catch return error.BadArguments;
            if (value != .array or value.array.items.len == 0 or value.array.items[0] != .string) return error.BadArguments;
            const name = value.array.items[0].string;
            // One `if` per public function of Handlers, written out by the compiler: the names are known while compiling.
            inline for (@typeInfo(Handlers).@"struct".decl_names) |decl| {
                const handler = @field(Handlers, decl);
                if (@typeInfo(@TypeOf(handler)) == .@"fn" and std.mem.eql(u8, decl, name)) {
                    socket.arena = arena;
                    return call(socket, handler, value.array.items[1..], packet.id, arena);
                }
            }
            return error.UnknownEvent;
        }
    };
}

/// Calls `handler` with the socket and the JSON arguments, each parsed into the type its parameter has; then, if the
/// client asked for an acknowledgement, sends the handler's result back as one.
fn call(socket: *Socket, comptime handler: anytype, json_args: []const std.json.Value, id: ?u64, arena: std.mem.Allocator) !void {
    const params = @typeInfo(@TypeOf(handler)).@"fn".param_types;
    if (json_args.len != params.len - 1) return error.BadArguments;
    var args: std.meta.ArgsTuple(@TypeOf(handler)) = undefined;
    args[0] = socket;
    inline for (params[1..], 1..) |T, i| {
        args[i] = std.json.parseFromValueLeaky(T.?, arena, json_args[i - 1], .{}) catch return error.BadArguments;
    }
    const returned = @call(.auto, handler, args);
    const result = if (@typeInfo(@TypeOf(returned)) == .error_union) try returned else returned;
    const ack_id = id orelse return; // no acknowledgement asked for
    var json: std.Io.Writer.Allocating = .init(arena);
    if (@TypeOf(result) == void) {
        try json.writer.writeAll("[]");
    } else {
        try std.json.Stringify.value(.{result}, .{}, &json.writer); // a one-value tuple: a JSON array of one
    }
    try socket.send(.{ .type = .ack, .id = ack_id, .data = json.written() });
}

/// Handlers for the tests: each public function is an event, named after it.
const TestEvents = struct {
    pub fn add(_: *Socket, a: i64, b: i64) i64 {
        return a + b;
    }
    pub fn greet(socket: *Socket, name: []const u8) !void {
        try socket.emit("greeting", .{ "hello", name });
    }
};

/// A socket whose frames go into a buffer, so a test can read what was sent.
const Capture = struct {
    buf: [1024]u8 = undefined,
    w: std.Io.Writer = undefined,
    conn: engine.Conn = undefined,
    socket: Socket = undefined,

    fn init(c: *Capture) void {
        c.w = .fixed(&c.buf);
        c.conn = .{ .io = std.testing.io, .out = &c.w, .sid = @splat('s') };
        c.socket = .{ .conn = &c.conn, .gpa = std.testing.allocator, .sid = @splat('x') };
    }
    /// The Engine.IO payload of each frame sent, in order (frames here are short: a 2-byte header).
    fn sent(c: *Capture, i: usize) []const u8 {
        var rest = c.w.buffered();
        var n: usize = 0;
        while (true) : (n += 1) {
            const len = rest[1];
            if (n == i) return rest[2 .. 2 + len];
            rest = rest[2 + len ..];
        }
    }
};

test "connecting: the default namespace is accepted with a sid, others refused" {
    var c: Capture = .{};
    c.init();
    try Server(TestEvents).handle(&c.socket, "0");
    try std.testing.expectEqualStrings("40{\"sid\":\"xxxxxxxxxxxxxxxxxxxx\"}", c.sent(0));
    try Server(TestEvents).handle(&c.socket, "0/admin,");
    try std.testing.expectEqualStrings("44/admin,{\"message\":\"Invalid namespace\"}", c.sent(1));
}

test "an event reaches the handler with its name; a return value answers the acknowledgement" {
    var c: Capture = .{};
    c.init();
    try Server(TestEvents).handle(&c.socket, "0");
    try Server(TestEvents).handle(&c.socket, "27[\"add\",2,3]");
    try std.testing.expectEqualStrings("437[5]", c.sent(1));
    try Server(TestEvents).handle(&c.socket, "2[\"greet\",\"Ada\"]");
    try std.testing.expectEqualStrings("42[\"greeting\",\"hello\",\"Ada\"]", c.sent(2));
}

test "an unknown event, wrong arguments, or an event before connecting: errors, and nothing sent" {
    var c: Capture = .{};
    c.init();
    try std.testing.expectError(error.NotConnected, Server(TestEvents).handle(&c.socket, "2[\"add\",2,3]"));
    try Server(TestEvents).handle(&c.socket, "0");
    try std.testing.expectError(error.UnknownEvent, Server(TestEvents).handle(&c.socket, "2[\"fly\"]"));
    try std.testing.expectError(error.BadArguments, Server(TestEvents).handle(&c.socket, "2[\"add\",\"two\",3]"));
    try std.testing.expectError(error.BadArguments, Server(TestEvents).handle(&c.socket, "2[\"add\",2]"));
    try std.testing.expectError(error.BadArguments, Server(TestEvents).handle(&c.socket, "2{\"add\":1}"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, c.w.buffered(), "\x81")); // only the connect reply
}
