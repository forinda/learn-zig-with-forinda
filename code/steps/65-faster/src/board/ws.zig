//! WebSocket (RFC 6455) by hand: the handshake's key, and frames, bit by bit.

const std = @import("std");

/// The server's answer to a client's Sec-WebSocket-Key: SHA-1 of the key and a fixed GUID, in base64. It proves the
/// server read the request and speaks WebSocket (a plain HTTP server couldn't produce it by accident).
pub fn acceptKey(key: []const u8, buf: *[28]u8) []const u8 {
    var sha1 = std.crypto.hash.Sha1.init(.{});
    sha1.update(key);
    sha1.update("258EAFA5-E914-47DA-95CA-C5AB0DC85B11"); // the same for every WebSocket server: RFC 6455
    var digest: [20]u8 = undefined;
    sha1.final(&digest);
    return std.base64.standard.Encoder.encode(buf, &digest);
}

pub const Opcode = enum(u4) { continuation = 0, text = 1, binary = 2, close = 8, ping = 9, pong = 10, _ };

/// A frame's first byte. Fields of a packed struct are laid out from the lowest bit up: the opcode is bits 0-3, the
/// fin bit is bit 7. (RFC 6455 draws the same byte from the highest bit down.)
const Byte0 = packed struct(u8) { opcode: Opcode, reserved: u3 = 0, fin: bool = true };

/// The second byte: a 7-bit length (126 and 127 mean "a longer length follows"), and whether a mask follows.
const Byte1 = packed struct(u8) { len: u7, masked: bool };

/// Writes one frame from the server: never masked (only clients mask). The length is as short as it can be.
pub fn writeFrame(w: *std.Io.Writer, opcode: Opcode, payload: []const u8) !void {
    try writeHeader(w, opcode, payload.len, false);
    try w.writeAll(payload);
}

/// A frame's header alone, for a payload written after it in pieces (`len` bytes in all).
pub fn writeHeader(w: *std.Io.Writer, opcode: Opcode, len: usize, masked: bool) !void {
    try w.writeByte(@bitCast(Byte0{ .opcode = opcode }));
    if (len < 126) {
        try w.writeByte(@bitCast(Byte1{ .len = @intCast(len), .masked = masked }));
    } else if (len <= std.math.maxInt(u16)) {
        try w.writeByte(@bitCast(Byte1{ .len = 126, .masked = masked }));
        try w.writeInt(u16, @intCast(len), .big); // network byte order: biggest byte first
    } else {
        try w.writeByte(@bitCast(Byte1{ .len = 127, .masked = masked }));
        try w.writeInt(u64, len, .big);
    }
}

/// A frame as a client sends it: masked with `mask` (a real client picks four random bytes for every frame).
pub fn writeMaskedFrame(w: *std.Io.Writer, opcode: Opcode, payload: []const u8, mask: [4]u8) !void {
    try writeHeader(w, opcode, payload.len, true);
    try w.writeAll(&mask);
    for (payload, 0..) |byte, i| try w.writeByte(byte ^ mask[i % 4]);
}

pub const Frame = struct { opcode: Opcode, payload: []u8, fin: bool };

/// Reads one frame from a client into `buf`. A client must mask every frame; a length bigger than `buf` is refused
/// before anything is read into it, so a frame claiming eight exabytes costs nothing.
pub fn readFrame(r: *std.Io.Reader, buf: []u8) !Frame {
    const b0: Byte0 = @bitCast(try r.takeByte());
    const b1: Byte1 = @bitCast(try r.takeByte());
    switch (b0.opcode) {
        .continuation, .text, .binary, .close, .ping, .pong => {},
        _ => return error.BadOpcode,
    }
    if (!b1.masked) return error.Unmasked;
    const len: u64 = switch (b1.len) {
        126 => try r.takeInt(u16, .big),
        127 => try r.takeInt(u64, .big),
        else => b1.len,
    };
    if (len > buf.len) return error.FrameTooBig;
    const mask = (try r.takeArray(4)).*; // a copy: reading the payload may move the reader's buffer
    const payload = buf[0..@intCast(len)];
    try r.readSliceAll(payload);
    for (payload, 0..) |*byte, i| byte.* ^= mask[i % 4]; // unmask: each byte XOR one of the four mask bytes
    return .{ .opcode = b0.opcode, .payload = payload, .fin = b0.fin };
}

test "the accept key for the RFC's example key" {
    var buf: [28]u8 = undefined;
    try std.testing.expectEqualStrings("s3pPLMBiTxaQ9kYGzzhZRbK+xOo=", acceptKey("dGhlIHNhbXBsZSBub25jZQ==", &buf));
}

test "a frame's length takes 1, 3 or 9 bytes, by how long the payload is" {
    var buf: [70_100]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeFrame(&w, .text, "Hello");
    try std.testing.expectEqualSlices(u8, &.{ 0x81, 0x05, 'H', 'e', 'l', 'l', 'o' }, w.buffered());
    w.end = 0;
    try writeFrame(&w, .text, &(@as([300]u8, @splat('x'))));
    try std.testing.expectEqualSlices(u8, &.{ 0x81, 126, 0x01, 0x2c }, w.buffered()[0..4]); // 126: a u16 follows
    w.end = 0;
    try writeFrame(&w, .binary, &(@as([70_000]u8, @splat('x'))));
    try std.testing.expectEqualSlices(u8, &.{ 0x82, 127, 0, 0, 0, 0, 0, 0x01, 0x11, 0x70 }, w.buffered()[0..10]); // a u64
}

test "a client's masked frame, from the RFC: \"Hello\"" {
    var r: std.Io.Reader = .fixed(&.{ 0x81, 0x85, 0x37, 0xfa, 0x21, 0x3d, 0x7f, 0x9f, 0x4d, 0x51, 0x58 });
    var payload: [64]u8 = undefined;
    const frame = try readFrame(&r, &payload);
    try std.testing.expectEqual(Opcode.text, frame.opcode);
    try std.testing.expectEqualStrings("Hello", frame.payload);
}

test "frames a server must refuse: unmasked, too big, an unknown opcode" {
    var payload: [64]u8 = undefined;
    var unmasked: std.Io.Reader = .fixed(&.{ 0x81, 0x05, 'H', 'e', 'l', 'l', 'o' });
    try std.testing.expectError(error.Unmasked, readFrame(&unmasked, &payload));
    var huge: std.Io.Reader = .fixed(&.{ 0x82, 0xff, 0x7f, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 1, 2, 3, 4 });
    try std.testing.expectError(error.FrameTooBig, readFrame(&huge, &payload)); // and nothing allocated
    var odd: std.Io.Reader = .fixed(&.{ 0x83, 0x80, 1, 2, 3, 4 });
    try std.testing.expectError(error.BadOpcode, readFrame(&odd, &payload));
}

test "a client's frame is masked, and reads back" {
    var buf: [64]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeMaskedFrame(&w, .text, "Hello", .{ 0x37, 0xfa, 0x21, 0x3d });
    try std.testing.expectEqualSlices(u8, &.{ 0x81, 0x85, 0x37, 0xfa, 0x21, 0x3d, 0x7f, 0x9f, 0x4d, 0x51, 0x58 }, w.buffered()); // the RFC's
}
