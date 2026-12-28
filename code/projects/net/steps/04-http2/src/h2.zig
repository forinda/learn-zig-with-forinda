//! HTTP/2: many conversations down one connection, in frames rather than lines of text.
//!
//! HTTP/1.1 put one request on one connection at a time, so a browser opened six and queued the rest. HTTP/2 puts
//! them all on one connection as numbered streams, interleaved frame by frame.
//!
//! It also inherits the problem the next step exists to remove, and the last test here measures it.

const std = @import("std");

/// The nine bytes in front of every frame: three of length, one of kind, one of flags, four of stream.
pub const header_len = 9;

/// The frames this step uses. The numbers are the ones on the wire.
pub const Kind = enum(u8) {
    data = 0,
    headers = 1,
    settings = 4,
    window_update = 8,
    _,
};

/// One frame: what it is, which stream it belongs to, and its payload.
pub const Frame = struct {
    kind: Kind,
    flags: u8,
    /// Zero means the connection itself rather than any one stream.
    stream: u31,
    payload: []const u8,
};

test "a frame round-trips through its nine-byte header" {
    const gpa = std.testing.allocator;
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const sent: Frame = .{ .kind = .headers, .flags = 0x04, .stream = 1, .payload = "hello" };
    try writeFrame(&out.writer, sent);
    try std.testing.expectEqual(@as(usize, header_len + 5), out.written().len);
    const read = try readFrame(out.written());
    try std.testing.expectEqual(sent.kind, read.kind);
    try std.testing.expectEqual(sent.flags, read.flags);
    try std.testing.expectEqual(sent.stream, read.stream);
    try std.testing.expectEqualStrings(sent.payload, read.payload);
}

test "the top bit of the stream id is reserved and ignored" {
    const gpa = std.testing.allocator;
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try writeFrame(&out.writer, .{ .kind = .data, .flags = 0, .stream = 1, .payload = "x" });
    // Set the reserved bit a sender must leave clear; a receiver must read the id as though it were not there.
    var bytes = try gpa.dupe(u8, out.written());
    defer gpa.free(bytes);
    bytes[5] |= 0x80;
    try std.testing.expectEqual(@as(u31, 1), (try readFrame(bytes)).stream);
}

test "a frame claiming more payload than arrived is refused" {
    var header: [header_len]u8 = @splat(0);
    std.mem.writeInt(u24, header[0..3], 100, .big); // a hundred bytes of payload, and none of them here
    try std.testing.expectError(error.Incomplete, readFrame(&header));
}

test "a frame claiming the largest payload the length field holds is refused, not a crash" {
    // Three bytes of 0xff. The length and the nine-byte header do not fit in the length field's own type, so a
    // narrow addition here is a panic a peer can trigger with a frame header and nothing else.
    var header: [header_len]u8 = @splat(0);
    std.mem.writeInt(u24, header[0..3], 0xff_ffff, .big);
    try std.testing.expectError(error.Incomplete, readFrame(&header));
}

test "a stream cannot send past its flow-control window" {
    const gpa = std.testing.allocator;
    var connection: Connection = .init(gpa);
    defer connection.deinit();
    try connection.open(1);
    connection.streams.items[0].window = 10;
    try connection.send(1, "0123456789"); // exactly the window
    try std.testing.expectEqual(@as(u31, 0), connection.windowAvailable(1));
    try std.testing.expectError(error.WouldBlock, connection.send(1, "x"));
    // A window update from the receiver lets it continue.
    try connection.update(1, 5);
    try std.testing.expectEqual(@as(u31, 5), connection.windowAvailable(1));
    try connection.send(1, "abcde");
}

test "sending on a stream that was never opened is an error" {
    const gpa = std.testing.allocator;
    var connection: Connection = .init(gpa);
    defer connection.deinit();
    try std.testing.expectError(error.NoSuchStream, connection.send(3, "x"));
}

test "one slow stream holds up the others on a single connection" {
    // Two streams' frames, interleaved, down one ordered connection. The first stream's second frame is lost.
    //
    // TCP delivers in order and will not hand over anything behind a gap, so everything after that frame waits -
    // including the second stream's frames, which arrived and have nothing to do with the loss. Both streams pay.
    //
    // This number is what the next step removes.
    const cost = headOfLine(.{ .frames = 8, .lost = 3 });
    // Eight frames, four each. Frame 3 is lost, so frames 4 to 7 sit in the receiver's buffer and cannot be
    // handed over: four frames wait on one that went missing, and they belong to both streams.
    try std.testing.expectEqual(@as(usize, 4), cost.delayed_frames);
    try std.testing.expectEqual(@as(usize, 2), cost.delayed_streams);
}

// #region frames
/// Writes one frame: its nine-byte header, then its payload.
pub fn writeFrame(w: *std.Io.Writer, frame: Frame) !void {
    if (frame.payload.len > std.math.maxInt(u24)) return error.FrameTooBig;
    try w.writeInt(u24, @intCast(frame.payload.len), .big);
    try w.writeByte(@intFromEnum(frame.kind));
    try w.writeByte(frame.flags);
    try w.writeInt(u32, frame.stream, .big);
    try w.writeAll(frame.payload);
}

/// Reads one frame's header and the payload it promised.
///
/// The length is three bytes the sender chose, so what arrived is checked against what was claimed. The top bit
/// of the stream id is reserved: a sender must leave it clear and a receiver must read the id as though it were
/// not there, which is why this masks rather than rejecting.
pub fn readFrame(bytes: []const u8) !Frame {
    if (bytes.len < header_len) return error.Incomplete;
    // usize, not u24: a sender controls these three bytes, and 0xffffff + 9 does not fit in a u24. Adding in the
    // narrow type panics on the largest length a peer can legally write, so the widening is the check.
    const length: usize = std.mem.readInt(u24, bytes[0..3], .big);
    if (bytes.len - header_len < length) return error.Incomplete;
    return .{
        .kind = @enumFromInt(bytes[3]),
        .flags = bytes[4],
        .stream = @truncate(std.mem.readInt(u32, bytes[5..9], .big)),
        .payload = bytes[header_len..][0..length],
    };
}
// #endregion frames

// #region streams
/// One conversation on the connection.
pub const Stream = struct {
    id: u31,
    /// How many more bytes this stream may send before the receiver says otherwise.
    ///
    /// Per stream, not per connection: without it one large download would fill the connection and every other
    /// stream on it would stop, which is the thing streams exist to avoid.
    window: u31 = 65_535,
    sent: usize = 0,
};

pub const Connection = struct {
    gpa: std.mem.Allocator,
    streams: std.ArrayList(Stream),

    pub fn init(gpa: std.mem.Allocator) Connection {
        return .{ .gpa = gpa, .streams = .empty };
    }

    pub fn deinit(connection: *Connection) void {
        connection.streams.deinit(connection.gpa);
        connection.* = undefined;
    }

    pub fn open(connection: *Connection, id: u31) !void {
        try connection.streams.append(connection.gpa, .{ .id = id });
    }

    fn find(connection: *Connection, id: u31) !*Stream {
        for (connection.streams.items) |*stream| if (stream.id == id) return stream;
        return error.NoSuchStream;
    }

    /// How many more bytes this stream may send.
    pub fn windowAvailable(connection: *Connection, id: u31) u31 {
        const stream = connection.find(id) catch return 0;
        return stream.window;
    }

    /// Sends bytes on a stream, or refuses when its window will not take them.
    pub fn send(connection: *Connection, id: u31, bytes: []const u8) !void {
        const stream = try connection.find(id);
        if (bytes.len > stream.window) return error.WouldBlock;
        stream.window -= @intCast(bytes.len);
        stream.sent += bytes.len;
    }

    /// The receiver has read some of what was sent, so the stream may send that much more.
    pub fn update(connection: *Connection, id: u31, by: u31) !void {
        const stream = try connection.find(id);
        stream.window = std.math.add(u31, stream.window, by) catch return error.WindowTooBig;
    }
};
// #endregion streams

// #region headofline
/// What one lost frame costs when every stream shares one ordered connection.
pub const Cost = struct {
    /// Frames that arrived but could not be delivered, because something in front of them had not.
    delayed_frames: usize,
    /// How many separate streams those frames belonged to.
    delayed_streams: usize,
};

pub const Pattern = struct {
    /// How many frames are sent, alternating between stream 1 and stream 2.
    frames: usize,
    /// Which frame (counting from zero) the link eats.
    lost: usize,
};

/// Interleaves frames from two streams, loses one, and counts what waits behind it.
///
/// Nothing here is about HTTP/2's own rules. It is about the connection underneath: TCP hands bytes to the
/// program in the order they were sent and will not skip a gap, so a receiver cannot be given frame five while
/// frame four is missing - even when frame five belongs to another stream entirely and is sitting in its buffer.
pub fn headOfLine(pattern: Pattern) Cost {
    var delayed: usize = 0;
    var streams: [2]bool = .{ false, false };
    for (0..pattern.frames) |i| {
        if (i <= pattern.lost) continue; // the lost frame itself is not "delayed", it is gone until resent
        delayed += 1;
        streams[i % 2] = true;
    }
    var count: usize = 0;
    for (streams) |touched| if (touched) {
        count += 1;
    };
    return .{ .delayed_frames = delayed, .delayed_streams = count };
}
// #endregion headofline
