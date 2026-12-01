//! Socket.IO v5 packets: what rides inside an Engine.IO message. A type digit, then an optional namespace (ending in a
//! comma), an optional acknowledgement id, and JSON.
//!
//!     0                       connect to "/"
//!     0/admin,                connect to the /admin namespace
//!     2["hello",{"riders":8}] an event
//!     21["start",{"seed":7}]  an event that wants an answer: acknowledgement id 1
//!     31[{"ok":true}]         the answer to id 1

const std = @import("std");

// #region packet
pub const Type = enum(u8) { connect = '0', disconnect = '1', event = '2', ack = '3', connect_error = '4' };

/// One packet. Its slices point into the text it was parsed from: good as long as that text is.
pub const Packet = struct {
    type: Type,
    nsp: []const u8 = "/",
    id: ?u64 = null, // an acknowledgement id: the sender wants an answer
    data: []const u8 = "", // JSON, as text: an array for events and acks, an object for connect

    pub fn parse(text: []const u8) !Packet {
        if (text.len == 0) return error.BadType;
        var packet: Packet = .{
            .type = switch (text[0]) {
                '0'...'4' => @fromBackingInt(@intCast(text[0])),
                '5', '6' => return error.Binary, // binary attachments: not supported by this server
                else => return error.BadType,
            },
        };
        var rest = text[1..];
        if (rest.len > 0 and rest[0] == '/') { // a namespace, ending at a comma
            const comma = std.mem.indexOfScalar(u8, rest, ',') orelse return error.BadNamespace;
            packet.nsp = rest[0..comma];
            rest = rest[comma + 1 ..];
        }
        const digits = for (rest, 0..) |c, i| {
            if (!std.ascii.isDigit(c)) break i;
        } else rest.len;
        if (digits > 0) {
            packet.id = std.fmt.parseInt(u64, rest[0..digits], 10) catch return error.BadAckId; // too big
            rest = rest[digits..];
        }
        packet.data = rest;
        return packet;
    }

    /// The packet as text: the inverse of `parse` ("/" is the default namespace, so it isn't written).
    pub fn write(packet: Packet, w: *std.Io.Writer) !void {
        try w.writeByte(@backingInt(packet.type));
        if (!std.mem.eql(u8, packet.nsp, "/")) try w.print("{s},", .{packet.nsp});
        if (packet.id) |id| try w.print("{d}", .{id});
        try w.writeAll(packet.data);
    }
};
// #endregion packet

// #region tests
/// Packets exactly as the reference server (socket.io 4) and client sent them, after the Engine.IO "4".
const captured = [_][]const u8{
    "0",
    "0{\"sid\":\"lsu5i_hgOU0PnGMwAAAA\"}",
    "21[\"start\",{\"seed\":7}]",
    "0/admin,",
    "2[\"hello\",{\"riders\":8}]",
    "31[{\"ok\":true,\"seed\":7}]",
    "0/admin,{\"sid\":\"LYaj1GCPOAmOIsTnAAAB\"}",
    "2/admin,[\"hi\",\"admin\"]",
    "4/admin,{\"message\":\"Invalid namespace\"}",
};

test "the captured packets parse, and write back byte for byte" {
    for (captured) |text| {
        const packet = try Packet.parse(text);
        var buf: [128]u8 = undefined;
        var w: std.Io.Writer = .fixed(&buf);
        try packet.write(&w);
        try std.testing.expectEqualStrings(text, w.buffered());
    }
}

test "the parts of a packet" {
    const start = try Packet.parse("21[\"start\",{\"seed\":7}]");
    try std.testing.expectEqual(Type.event, start.type);
    try std.testing.expectEqualStrings("/", start.nsp);
    try std.testing.expectEqual(@as(?u64, 1), start.id);
    try std.testing.expectEqualStrings("[\"start\",{\"seed\":7}]", start.data);
    const admin = try Packet.parse("2/admin,[\"hi\",\"admin\"]");
    try std.testing.expectEqualStrings("/admin", admin.nsp);
    try std.testing.expectEqual(@as(?u64, null), admin.id);
}

test "packets that aren't Socket.IO are refused" {
    try std.testing.expectError(error.BadType, Packet.parse("9"));
    try std.testing.expectError(error.BadType, Packet.parse(""));
    try std.testing.expectError(error.Binary, Packet.parse("51-[\"file\",{\"_placeholder\":true,\"num\":0}]"));
    try std.testing.expectError(error.BadNamespace, Packet.parse("2/admin[\"hi\"]")); // no comma
    const forty_digits: [40]u8 = @splat('9');
    try std.testing.expectError(error.BadAckId, Packet.parse("2" ++ forty_digits ++ "[\"x\"]")); // too big for a u64
}

test "fuzz: random and mutated packets never crash the parser" {
    var prng: std.Random.DefaultPrng = .init(0x51_0);
    const random = prng.random();
    var buf: [64]u8 = undefined;
    for (0..20_000) |i| {
        var len = random.uintLessThan(usize, buf.len);
        if (i % 2 == 0) {
            random.bytes(buf[0..len]); // pure noise
        } else { // a real packet with a few bytes changed: closer to the edge cases
            const base = captured[random.uintLessThan(usize, captured.len)];
            len = @min(base.len, buf.len);
            @memcpy(buf[0..len], base[0..len]);
            for (0..3) |_| buf[random.uintLessThan(usize, len)] = random.int(u8);
        }
        const text = buf[0..len];
        if (Packet.parse(text)) |packet| {
            var out: [128]u8 = undefined;
            var w: std.Io.Writer = .fixed(&out);
            packet.write(&w) catch {}; // whatever parses must write without crashing
        } else |_| {}
    }
}
// #endregion tests
