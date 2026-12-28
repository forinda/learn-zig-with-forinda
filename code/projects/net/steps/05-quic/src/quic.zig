//! QUIC: the same streams as HTTP/2, over UDP, where one stream's loss is nobody else's problem.
//!
//! The handshake is **not** implemented here. QUIC folds TLS into its transport, which is most of a rewrite of
//! step 2, and the page explains how that works rather than building it. What is built is the part that makes
//! QUIC worth the trouble: reassembly per stream, so a gap in one stream does not hold up another.

const std = @import("std");
const Allocator = std.mem.Allocator;

test "a variable-length integer round-trips at each of its four sizes" {
    // QUIC's integers are 1, 2, 4 or 8 bytes, chosen by the top two bits, so a small number costs one byte and a
    // large one still fits. These four are the examples in RFC 9000's own table.
    const gpa = std.testing.allocator;
    for ([_]struct { u64, usize }{
        .{ 37, 1 },
        .{ 15_293, 2 },
        .{ 494_878_333, 4 },
        .{ 151_288_809_941_952_652, 8 },
    }) |case| {
        const value, const want_len = case;
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        try writeVarint(&out.writer, value);
        try std.testing.expectEqual(want_len, out.written().len);
        const read, const used = try readVarint(out.written());
        try std.testing.expectEqual(value, read);
        try std.testing.expectEqual(want_len, used);
    }
}

test "a varint with fewer bytes than its prefix promises is an error" {
    // The first two bits say how many bytes follow. A sender can set them and send fewer.
    const truncated = [_]u8{0xc0}; // says eight bytes, carries one
    try std.testing.expectError(error.Incomplete, readVarint(&truncated));
}

test "frames arriving in order are readable immediately" {
    const gpa = std.testing.allocator;
    var stream: Stream = .init(gpa, 0);
    defer stream.deinit();
    try stream.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "01234567" });
    try std.testing.expectEqualStrings("01234567", stream.readable());
    try stream.receive(.{ .stream = 0, .offset = 8, .fin = false, .data = "89abcdef" });
    try std.testing.expectEqualStrings("0123456789abcdef", stream.readable());
}

test "a frame that leaves a gap is held until the gap is filled" {
    const gpa = std.testing.allocator;
    var stream: Stream = .init(gpa, 0);
    defer stream.deinit();
    // The second half arrives first. Handing it over now would give the reader bytes 8 to 15 as though they were
    // the start of the stream, which is worse than making it wait.
    try stream.receive(.{ .stream = 0, .offset = 8, .fin = false, .data = "89abcdef" });
    try std.testing.expectEqualStrings("", stream.readable());
    try stream.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "01234567" });
    try std.testing.expectEqualStrings("0123456789abcdef", stream.readable());
}

test "a duplicate frame is not delivered twice" {
    const gpa = std.testing.allocator;
    var stream: Stream = .init(gpa, 0);
    defer stream.deinit();
    try stream.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "0123" });
    try stream.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "0123" });
    try std.testing.expectEqualStrings("0123", stream.readable());
}

test "a frame overlapping what has already been read is trimmed, not refused" {
    const gpa = std.testing.allocator;
    var stream: Stream = .init(gpa, 0);
    defer stream.deinit();
    try stream.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "0123" });
    // A retransmission can legitimately overlap: the sender did not know how much arrived.
    try stream.receive(.{ .stream = 0, .offset = 2, .fin = false, .data = "234567" });
    try std.testing.expectEqualStrings("01234567", stream.readable());
}

test "a stream will not buffer unlimited bytes a sender placed out of order" {
    const gpa = std.testing.allocator;
    var stream: Stream = .init(gpa, 0);
    defer stream.deinit();
    stream.limit = 96; // two eight-byte pieces, tracking included, and no room for a third
    // Every frame leaves a gap in front of it, so every one is held. Nothing is ever readable, and without a
    // bound a sender choosing offsets decides how much memory the receiver spends.
    try stream.receive(.{ .stream = 0, .offset = 100, .fin = false, .data = "01234567" });
    try stream.receive(.{ .stream = 0, .offset = 200, .fin = false, .data = "89abcdef" });
    try std.testing.expectEqualStrings("", stream.readable());
    try std.testing.expectError(error.TooMuchHeld, stream.receive(.{
        .stream = 0,
        .offset = 300,
        .fin = false,
        .data = "x",
    }));
}

test "empty frames that leave gaps cannot fill the buffer for free" {
    const gpa = std.testing.allocator;
    var stream: Stream = .init(gpa, 0);
    defer stream.deinit();
    stream.limit = 256;
    // Not one payload byte between them. Each still costs a piece to track, so a bound counting only payload is
    // no bound at all - the same hole HPACK's 32-byte allowance exists to close, one step earlier.
    var offset: u62 = 100;
    var sent: usize = 0;
    while (offset < 10_000) : (offset += 4) {
        stream.receive(.{ .stream = 0, .offset = offset, .fin = false, .data = "" }) catch |err| {
            try std.testing.expectEqual(error.TooMuchHeld, err);
            try std.testing.expect(sent < 32); // bounded by the limit, not by how many were sent
            return;
        };
        sent += 1;
    }
    return error.TestUnboundedBuffer;
}

test "a stalled stream does not hold up another" {
    // The same eight frames and the same loss as step 4's measurement, over per-stream reassembly instead of one
    // ordered connection. Step 4 had four frames waiting across two streams. Here the stream that lost nothing
    // waits for nothing.
    const gpa = std.testing.allocator;
    var connection: Connection = .init(gpa);
    defer connection.deinit();
    const cost = try connection.deliver(.{ .frames = 8, .lost = 3 });
    try std.testing.expectEqual(@as(usize, 2), cost.delayed_frames);
    try std.testing.expectEqual(@as(usize, 1), cost.delayed_streams);
}

// #region varint
/// Reads one variable-length integer: the top two bits give its length, the rest are the number.
pub fn readVarint(bytes: []const u8) !struct { u64, usize } {
    if (bytes.len == 0) return error.Incomplete;
    const len: usize = @as(usize, 1) << @intCast(bytes[0] >> 6);
    if (bytes.len < len) return error.Incomplete;
    var value: u64 = bytes[0] & 0x3f;
    for (bytes[1..len]) |byte| value = (value << 8) | byte;
    return .{ value, len };
}

/// Writes a number in the fewest of the four sizes that holds it.
pub fn writeVarint(w: *std.Io.Writer, value: u64) !void {
    if (value < 1 << 6) {
        try w.writeByte(@intCast(value));
    } else if (value < 1 << 14) {
        try w.writeInt(u16, @as(u16, @intCast(value)) | 0x4000, .big);
    } else if (value < 1 << 30) {
        try w.writeInt(u32, @as(u32, @intCast(value)) | 0x8000_0000, .big);
    } else if (value < 1 << 62) {
        try w.writeInt(u64, value | 0xc000_0000_0000_0000, .big);
    } else return error.TooBig;
}
// #endregion varint

// #region stream
/// A piece of one stream: where in that stream it belongs, and whether it is the end.
///
/// The offset is what makes QUIC's streams independent. A TCP segment says only "the next bytes"; a QUIC frame
/// says where it goes, so a receiver can put it in place without needing what came before it.
pub const StreamFrame = struct {
    stream: u62,
    offset: u62,
    fin: bool,
    data: []const u8,
};

/// One stream's reassembly: the contiguous bytes from its start, plus the pieces that arrived too early.
pub const Stream = struct {
    gpa: Allocator,
    id: u62,
    /// Bytes from offset 0, with no gaps. Only these may be handed to the reader.
    in_order: std.ArrayList(u8),
    /// Pieces past the first gap, kept until what precedes them arrives.
    waiting: std.ArrayList(Piece),
    /// How many bytes may be held out of order at once, tracking included.
    ///
    /// A gap is the sender's to create: it picks the offsets, so without a bound it decides how much memory the
    /// receiver spends on bytes nobody can read yet. This is QUIC's per-stream flow control, the same idea as
    /// step 4's window and for the same reason - and per stream rather than per connection, so one sender
    /// filling its own buffer does not take the others' room.
    limit: usize = 64 * 1024,
    held: usize = 0,

    /// What tracking one held piece costs against `limit`, over and above its bytes.
    ///
    /// Without it a sender sends frames carrying nothing at all, at offsets that each leave a gap: no payload,
    /// so no cost, and a list that grows as long as it keeps sending. HPACK charges 32 bytes an entry for
    /// exactly this reason one step earlier, and this is the same allowance for the same hole.
    const piece_overhead = 32;

    const Piece = struct { offset: u62, data: []u8 };

    pub fn init(gpa: Allocator, id: u62) Stream {
        return .{ .gpa = gpa, .id = id, .in_order = .empty, .waiting = .empty };
    }

    pub fn deinit(stream: *Stream) void {
        stream.in_order.deinit(stream.gpa);
        for (stream.waiting.items) |piece| stream.gpa.free(piece.data);
        stream.waiting.deinit(stream.gpa);
        stream.* = undefined;
    }

    /// Takes one frame, in whatever order it arrives.
    ///
    /// A frame wholly behind what is already in place is a duplicate and costs nothing; one that overlaps is
    /// trimmed rather than refused, because a sender that retransmits does not know how much arrived. Only a
    /// frame that would leave a gap is held back, and only up to `limit` bytes of it.
    pub fn receive(stream: *Stream, frame: StreamFrame) !void {
        const have = stream.in_order.items.len;
        if (frame.offset <= have) {
            const skip = have - frame.offset;
            if (skip < frame.data.len) try stream.in_order.appendSlice(stream.gpa, frame.data[skip..]);
            try stream.drain();
            return;
        }
        // Past the end of what is contiguous: keep it until the gap in front of it is filled.
        const cost = frame.data.len + piece_overhead;
        if (cost > stream.limit - stream.held) return error.TooMuchHeld;
        const copy = try stream.gpa.dupe(u8, frame.data);
        errdefer stream.gpa.free(copy);
        try stream.waiting.append(stream.gpa, .{ .offset = frame.offset, .data = copy });
        stream.held += cost;
    }

    /// Moves anything that is now contiguous out of `waiting` and into place, repeatedly: filling one gap can
    /// release several pieces at once.
    fn drain(stream: *Stream) !void {
        var moved = true;
        while (moved) {
            moved = false;
            var i: usize = 0;
            while (i < stream.waiting.items.len) {
                const piece = stream.waiting.items[i];
                const have = stream.in_order.items.len;
                if (piece.offset > have) {
                    i += 1;
                    continue;
                }
                const skip = have - piece.offset;
                if (skip < piece.data.len) try stream.in_order.appendSlice(stream.gpa, piece.data[skip..]);
                stream.held -= piece.data.len + piece_overhead;
                stream.gpa.free(piece.data);
                _ = stream.waiting.orderedRemove(i);
                moved = true;
            }
        }
    }

    /// The bytes a reader may have: everything from the start with no gap in it.
    pub fn readable(stream: *const Stream) []const u8 {
        return stream.in_order.items;
    }
};
// #endregion stream

// #region connection
/// What a loss cost, counted the same way step 4 counts it so the two can be compared.
pub const Cost = struct {
    delayed_frames: usize,
    delayed_streams: usize,
};

pub const Pattern = struct {
    frames: usize,
    lost: usize,
};

/// Several streams, each reassembled on its own.
pub const Connection = struct {
    gpa: Allocator,
    streams: std.ArrayList(Stream),

    pub fn init(gpa: Allocator) Connection {
        return .{ .gpa = gpa, .streams = .empty };
    }

    pub fn deinit(connection: *Connection) void {
        for (connection.streams.items) |*each| each.deinit();
        connection.streams.deinit(connection.gpa);
        connection.* = undefined;
    }

    /// The stream with this id, opening it if it is new.
    ///
    /// The pointer is good until the next `open`, which may move the list: use it before calling again, or keep
    /// the id and ask afresh. (A real implementation holds the streams somewhere that does not move them.)
    pub fn open(connection: *Connection, id: u62) !*Stream {
        for (connection.streams.items) |*existing| if (existing.id == id) return existing;
        try connection.streams.append(connection.gpa, .init(connection.gpa, id));
        return &connection.streams.items[connection.streams.items.len - 1];
    }

    /// Delivers `pattern.frames` frames alternating between two streams, losing one, and counts what waits.
    ///
    /// The comparison with step 4 is the whole point: there, everything behind the lost frame waited, whatever
    /// stream it belonged to. Here only the stream that lost something waits, because every other stream's bytes
    /// carry their own offsets and need nothing from it.
    pub fn deliver(connection: *Connection, pattern: Pattern) !Cost {
        for (0..pattern.frames) |i| {
            if (i == pattern.lost) continue; // eaten by the link
            const which: u62 = @intCast(i % 2);
            const s = try connection.open(which);
            // Each frame is four bytes at its own offset within its own stream.
            const offset: u62 = @intCast((i / 2) * 4);
            try s.receive(.{ .stream = which, .offset = offset, .fin = false, .data = "...." });
        }
        // Counted from the streams themselves rather than from the pattern: a piece in `waiting` is one that
        // arrived and cannot be handed over, which is exactly what head-of-line blocking costs.
        var delayed: usize = 0;
        var streams: usize = 0;
        for (connection.streams.items) |*each| {
            if (each.waiting.items.len == 0) continue;
            delayed += each.waiting.items.len;
            streams += 1;
        }
        return .{ .delayed_frames = delayed, .delayed_streams = streams };
    }
};
// #endregion connection
