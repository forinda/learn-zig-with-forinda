//! DNS: turning a name into an address, by asking a server that knows.

const std = @import("std");
const fixtures = @import("fixtures.zig");
const Allocator = std.mem.Allocator;

// #region format
/// A DNS message starts with twelve bytes: an id, two bytes of flags, and four counts.
pub const header_len = 12;

/// The 0x0200 bit of the flags: the answer did not fit in a datagram, so ask again over TCP.
const truncated_bit = 0x0200;

/// A pointer is a two-byte offset with its top two bits set, so a length byte of 192 or more is never a length.
const pointer_mark = 0xc0;

/// The most a whole name may hold. Longer than this is not a name, however the packet spells it.
const max_name_len = 255;

/// What is being asked about a name. The numbers are the ones on the wire.
pub const Kind = enum(u16) {
    a = 1,
    cname = 5,
    mx = 15,
    aaaa = 28,
};
// #endregion format

/// A question: a name, and what you want to know about it.
pub const Question = struct {
    name: []const u8,
    kind: Kind,
};

/// What an answer carries, which depends on what was asked.
pub const Data = union(Kind) {
    a: [4]u8,
    cname: []const u8,
    mx: struct { preference: u16, exchange: []const u8 },
    aaaa: [16]u8,
};

/// One answer: a name, what kind it is, how long it may be kept, and the data itself.
pub const Record = struct {
    name: []const u8,
    kind: Kind,
    ttl: u32,
    data: Data,
};

/// A reply: its answers, and whether the server said there are more it could not fit.
pub const Message = struct {
    answers: []Record,
    truncated: bool,

    pub fn deinit(message: *Message, gpa: Allocator) void {
        for (message.answers) |answer| freeRecord(answer, gpa);
        gpa.free(message.answers);
        message.* = undefined;
    }
};

fn freeRecord(record: Record, gpa: Allocator) void {
    gpa.free(record.name);
    switch (record.data) {
        .cname => |name| gpa.free(name),
        .mx => |mx| gpa.free(mx.exchange),
        else => {},
    }
}

// #region build
/// The bytes of a question, ready to send: the header, then the name as labels, then what is being asked.
pub fn build(gpa: Allocator, question: Question, id: u16) ![]u8 {
    var out: std.Io.Writer.Allocating = .init(gpa);
    errdefer out.deinit();
    const w = &out.writer;
    try w.writeInt(u16, id, .big);
    try w.writeInt(u16, 0x0100, .big); // ask the server to do the recursion
    try w.writeInt(u16, 1, .big); // one question
    try w.writeInt(u16, 0, .big); // and no answers, authority or additional records
    try w.writeInt(u16, 0, .big);
    try w.writeInt(u16, 0, .big);
    // the name, one label at a time: its length, then its bytes, and a zero where the name ends
    var labels = std.mem.splitScalar(u8, question.name, '.');
    var wire: usize = 1; // the zero byte that ends every name counts toward the limit
    while (labels.next()) |label| {
        if (label.len == 0 or label.len > 63) return error.BadName;
        // Each label costs its length byte as well as its bytes, so the 255 is reached sooner than the text
        // suggests: four labels of 63 are 255 characters of text and 257 bytes here.
        wire += 1 + label.len;
        if (wire > max_name_len) return error.NameTooLong;
        try w.writeByte(@intCast(label.len));
        try w.writeAll(label);
    }
    try w.writeByte(0);
    try w.writeInt(u16, @intFromEnum(question.kind), .big);
    try w.writeInt(u16, 1, .big); // class IN, the internet
    return out.toOwnedSlice();
}
// #endregion build

// #region names
/// Reads the name at `at`, following any pointers, and returns it with the offset just past it.
///
/// Two rules keep this finite, and both are needed.
///
/// Every jump must land strictly before anywhere the read has already been. "Backwards from the pointer itself"
/// is not enough: a label at offset 33 followed by a pointer at 38 back to 33 points backwards every single time
/// and still goes round for ever, adding its label on each pass. Holding a floor and lowering it means a packet
/// can only ever be walked towards its start, so the read runs out of packet.
///
/// And the name itself is capped. A DNS name may hold 255 bytes; beyond that it is not a name, whatever the
/// packet says. Without the cap, a parser builds whatever it is sent, which is how a small packet becomes a large
/// allocation.
///
/// Only the first jump moves the caller's offset, because everything after it is elsewhere in the packet.
fn readName(gpa: Allocator, packet: []const u8, at: usize) !struct { []const u8, usize } {
    var name: std.Io.Writer.Allocating = .init(gpa);
    errdefer name.deinit();
    var i = at;
    var after: ?usize = null;
    var wire: usize = 1; // the terminating zero, counted from the start
    var floor = at; // nowhere this read has been, or below, may be jumped to again
    while (true) {
        if (i >= packet.len) return error.Truncated;
        const length = packet[i];
        if (length & pointer_mark == pointer_mark) {
            if (i + 1 >= packet.len) return error.Truncated;
            if (after == null) after = i + 2;
            const target = (@as(usize, length & 0x3f) << 8) | packet[i + 1];
            if (target >= floor) return error.BadName; // level or forward: this is a cycle, not a name
            floor = target;
            i = target;
            continue;
        }
        if (length > 63) return error.BadName;
        if (length == 0) {
            i += 1;
            break;
        }
        if (i + 1 + length > packet.len) return error.Truncated;
        // The limit is on the wire form: every label carries a length byte, and a zero ends the name. Counting
        // the dotted text instead accepts names the protocol forbids - and the gap is not small, since it grows
        // by one for every label.
        wire += 1 + length;
        if (wire > max_name_len) return error.NameTooLong;
        const dot: usize = if (name.written().len == 0) 0 else 1;
        if (dot == 1) try name.writer.writeByte('.');
        try name.writer.writeAll(packet[i + 1 ..][0..length]);
        i += 1 + length;
    }
    return .{ try name.toOwnedSlice(), after orelse i };
}
// #endregion names

// #region parse
/// Reads a reply: its header, past its questions, then each answer the header promised.
pub fn parse(gpa: Allocator, packet: []const u8) !Message {
    if (packet.len < header_len) return error.Truncated;
    const flags = std.mem.readInt(u16, packet[2..4], .big);
    const questions = std.mem.readInt(u16, packet[4..6], .big);
    const answers = std.mem.readInt(u16, packet[6..8], .big);

    var at: usize = header_len;
    for (0..questions) |_| {
        const name, const next = try readName(gpa, packet, at);
        gpa.free(name); // the question's name is already known: it is what was asked
        if (next + 4 > packet.len) return error.Truncated;
        at = next + 4; // past its type and class
    }

    var found: std.ArrayList(Record) = .empty;
    errdefer {
        for (found.items) |record| freeRecord(record, gpa);
        found.deinit(gpa);
    }
    for (0..answers) |_| {
        const name, const next = try readName(gpa, packet, at);
        errdefer gpa.free(name);
        if (next + 10 > packet.len) return error.Truncated;
        const kind = std.mem.readInt(u16, packet[next..][0..2], .big);
        const ttl = std.mem.readInt(u32, packet[next + 4 ..][0..4], .big);
        const length = std.mem.readInt(u16, packet[next + 8 ..][0..2], .big);
        const body = next + 10;
        if (body + length > packet.len) return error.Truncated;
        at = body + length;
        const data = readData(gpa, packet, body, length, kind) catch |err| switch (err) {
            error.UnknownKind => {
                gpa.free(name); // a kind this step does not read is skipped, not an error
                continue;
            },
            else => return err,
        };
        try found.append(gpa, .{ .name = name, .kind = @enumFromInt(kind), .ttl = ttl, .data = data });
    }
    return .{ .answers = try found.toOwnedSlice(gpa), .truncated = flags & truncated_bit != 0 };
}

fn readData(gpa: Allocator, packet: []const u8, body: usize, length: u16, kind: u16) !Data {
    switch (kind) {
        @intFromEnum(Kind.a) => {
            if (length != 4) return error.BadRecord;
            return .{ .a = packet[body..][0..4].* };
        },
        @intFromEnum(Kind.aaaa) => {
            if (length != 16) return error.BadRecord;
            return .{ .aaaa = packet[body..][0..16].* };
        },
        @intFromEnum(Kind.cname) => {
            const name, const end = try readName(gpa, packet, body);
            errdefer gpa.free(name);
            // The name has to end exactly where the record said it would. Without this a record claiming one
            // byte of data can hold a two-byte pointer, and the name is read from bytes belonging to whatever
            // record comes next - or to nothing at all.
            if (end != body + length) return error.BadRecord;
            return .{ .cname = name };
        },
        @intFromEnum(Kind.mx) => {
            if (length < 3) return error.BadRecord;
            const preference = std.mem.readInt(u16, packet[body..][0..2], .big);
            const exchange, const end = try readName(gpa, packet, body + 2);
            errdefer gpa.free(exchange);
            if (end != body + length) return error.BadRecord;
            return .{ .mx = .{ .preference = preference, .exchange = exchange } };
        },
        else => return error.UnknownKind,
    }
}
// #endregion parse

// #region cache
/// Answers already received, each kept for as long as its own record said and no longer.
///
/// The time is given to `get` and `put` rather than read from the clock, so a test can decide what "later" means.
pub const Cache = struct {
    gpa: Allocator,
    entries: std.ArrayList(Entry),

    const Entry = struct { record: Record, until_s: i64 };

    pub fn init(gpa: Allocator) Cache {
        return .{ .gpa = gpa, .entries = .empty };
    }

    pub fn deinit(cache: *Cache) void {
        for (cache.entries.items) |entry| freeRecord(entry.record, cache.gpa);
        cache.entries.deinit(cache.gpa);
        cache.* = undefined;
    }

    /// Keeps a record until its ttl runs out, counting from `now_s`, replacing any record already held for that
    /// name and kind.
    ///
    /// Replacing rather than appending is the whole of it. `get` stops at the first match, so a second entry for
    /// a name would sit behind the first forever: once the first expired, every lookup would find it, see that
    /// it was stale, and give up without ever reaching the fresh answer directly behind it. The cache would get
    /// permanently colder the more often it was refreshed, and grow an entry each time.
    pub fn put(cache: *Cache, record: Record, now_s: i64) !void {
        // A ttl of zero means use this once and ask again. Keeping it is the single thing it forbids.
        if (record.ttl == 0) return;
        const kept = try copyRecord(record, cache.gpa);
        errdefer freeRecord(kept, cache.gpa);
        const fresh: Entry = .{ .record = kept, .until_s = now_s + record.ttl };
        for (cache.entries.items) |*entry| {
            if (entry.record.kind != record.kind) continue;
            if (!sameName(entry.record.name, record.name)) continue;
            freeRecord(entry.record, cache.gpa);
            entry.* = fresh;
            return;
        }
        try cache.entries.append(cache.gpa, fresh);
    }

    /// The record for this name and kind, or null when there is none or the one there has expired.
    pub fn get(cache: *Cache, name: []const u8, kind: Kind, now_s: i64) ?Record {
        for (cache.entries.items) |entry| {
            if (entry.record.kind != kind) continue;
            if (!sameName(entry.record.name, name)) continue;
            // At the deadline, not after it: "good for 60 seconds" from 0 means through second 59.
            if (now_s >= entry.until_s) return null;
            return entry.record;
        }
        return null;
    }
};

/// Whether two DNS names are the same name.
///
/// RFC 1035 3.1: case is not significant. A cache that compared bytes would miss WWW.EXAMPLE.COM after keeping
/// www.example.com and ask the network again for an answer it already had.
fn sameName(a: []const u8, b: []const u8) bool {
    return std.ascii.eqlIgnoreCase(a, b);
}

fn copyRecord(record: Record, gpa: Allocator) !Record {
    const name = try gpa.dupe(u8, record.name);
    errdefer gpa.free(name);
    const data: Data = switch (record.data) {
        .a => |address| .{ .a = address },
        .aaaa => |address| .{ .aaaa = address },
        .cname => |target| .{ .cname = try gpa.dupe(u8, target) },
        .mx => |mx| .{ .mx = .{ .preference = mx.preference, .exchange = try gpa.dupe(u8, mx.exchange) } },
    };
    return .{ .name = name, .kind = record.kind, .ttl = record.ttl, .data = data };
}
// #endregion cache

test "a question is built with one entry and the name in labels" {
    const gpa = std.testing.allocator;
    const bytes = try build(gpa, .{ .name = "www.example.com", .kind = .a }, 0x1234);
    defer gpa.free(bytes);
    try std.testing.expectEqual(@as(usize, 12 + 17 + 4), bytes.len);
    try std.testing.expectEqual(@as(u16, 0x1234), std.mem.readInt(u16, bytes[0..2], .big));
    try std.testing.expectEqual(@as(u16, 1), std.mem.readInt(u16, bytes[4..6], .big)); // one question
    // the name, as lengths and labels, with a zero to end it
    try std.testing.expectEqualSlices(u8, "\x03www\x07example\x03com\x00", bytes[12..29]);
    try std.testing.expectEqual(@as(u16, 1), std.mem.readInt(u16, bytes[29..31], .big)); // type A
}

test "an answer is read back with its address and ttl" {
    const gpa = std.testing.allocator;
    var message = try parse(gpa, &fixtures.a_response);
    defer message.deinit(gpa);
    try std.testing.expectEqual(@as(usize, 1), message.answers.len);
    const answer = message.answers[0];
    try std.testing.expectEqualStrings("www.example.com", answer.name);
    try std.testing.expectEqual(Kind.a, answer.kind);
    try std.testing.expectEqual(@as(u32, 3600), answer.ttl);
    try std.testing.expectEqual([4]u8{ 93, 184, 216, 34 }, answer.data.a);
}

test "a compressed name is followed to where it points" {
    const gpa = std.testing.allocator;
    var message = try parse(gpa, &fixtures.compressed_response);
    defer message.deinit(gpa);
    // "mail" spelled out, then a pointer to the "example.com" inside the question
    try std.testing.expectEqualStrings("mail.example.com", message.answers[0].name);
}

test "a name that points to itself is an error, not a hang" {
    const gpa = std.testing.allocator;
    try std.testing.expectError(error.BadName, parse(gpa, &fixtures.looping_pointer));
}

test "a name longer than DNS allows is refused before it is built" {
    // Five labels of 63 bytes is 320, past the 255 a name may hold. Without a total to check, a parser builds
    // whatever it is sent - and a label followed by a pointer back to it sends that total up without limit.
    const gpa = std.testing.allocator;
    try std.testing.expectError(error.NameTooLong, parse(gpa, &fixtures.overlong_name));
}

test "a label that points back to itself is refused" {
    const gpa = std.testing.allocator;
    try std.testing.expectError(error.BadName, parse(gpa, &fixtures.label_then_pointer));
}

test "an answer count larger than the packet is an error" {
    const gpa = std.testing.allocator;
    try std.testing.expectError(error.Truncated, parse(gpa, &fixtures.lying_count));
}

test "the truncation bit is reported so the caller can use TCP" {
    const gpa = std.testing.allocator;
    var message = try parse(gpa, &fixtures.truncated_response);
    defer message.deinit(gpa);
    try std.testing.expect(message.truncated);
    try std.testing.expectEqual(@as(usize, 0), message.answers.len);
}

test "a cached record is gone once its ttl has passed" {
    const gpa = std.testing.allocator;
    var cache: Cache = .init(gpa);
    defer cache.deinit();
    try cache.put(.{ .name = "www.example.com", .kind = .a, .ttl = 60, .data = .{ .a = .{ 93, 184, 216, 34 } } }, 0);
    try std.testing.expect(cache.get("www.example.com", .a, 59) != null);
    try std.testing.expect(cache.get("www.example.com", .a, 61) == null);
}

test "refreshing a name replaces it rather than hiding behind the stale one" {
    var cache: Cache = .init(std.testing.allocator);
    defer cache.deinit();
    const record: Record = .{ .name = "a.example", .kind = .a, .ttl = 60, .data = .{ .a = .{ 1, 2, 3, 4 } } };
    try cache.put(record, 0);
    // The server answers again before it expires, which is the ordinary case, not an edge one.
    try cache.put(.{ .name = "a.example", .kind = .a, .ttl = 60, .data = .{ .a = .{ 5, 6, 7, 8 } } }, 61);
    try std.testing.expectEqual(@as(usize, 1), cache.entries.items.len); // not two, one hiding the other
    const found = cache.get("a.example", .a, 62) orelse return error.TestExpectedHit;
    try std.testing.expectEqual([4]u8{ 5, 6, 7, 8 }, found.data.a);
}

test "a record is gone at its deadline, not one second after it" {
    var cache: Cache = .init(std.testing.allocator);
    defer cache.deinit();
    try cache.put(.{ .name = "a.example", .kind = .a, .ttl = 60, .data = .{ .a = .{ 1, 2, 3, 4 } } }, 0);
    try std.testing.expect(cache.get("a.example", .a, 59) != null);
    // "good for 60 seconds" means through second 59. At 60 the permission has run out.
    try std.testing.expect(cache.get("a.example", .a, 60) == null);
}

test "a record the server refuses to let us keep is not kept" {
    var cache: Cache = .init(std.testing.allocator);
    defer cache.deinit();
    // ttl 0 means use it once and ask again; caching it is the one thing it forbids.
    try cache.put(.{ .name = "a.example", .kind = .a, .ttl = 0, .data = .{ .a = .{ 1, 2, 3, 4 } } }, 0);
    try std.testing.expect(cache.get("a.example", .a, 0) == null);
    try std.testing.expectEqual(@as(usize, 0), cache.entries.items.len);
}

test "a name differing only in case is the same name" {
    var cache: Cache = .init(std.testing.allocator);
    defer cache.deinit();
    try cache.put(.{ .name = "www.example.com", .kind = .a, .ttl = 60, .data = .{ .a = .{ 1, 2, 3, 4 } } }, 0);
    // RFC 1035 3.1: comparisons are case-insensitive, and a resolver that misses here asks again for nothing.
    try std.testing.expect(cache.get("WWW.EXAMPLE.COM", .a, 1) != null);
}

test "a name at the wire limit is refused even when its text is short enough" {
    const gpa = std.testing.allocator;
    // Four labels of 63: 255 bytes of text, but 4 x (1 + 63) + 1 = 257 bytes on the wire. The limit DNS sets is
    // on the wire form, and counting the dotted text instead lets a forbidden name through.
    const label: [63]u8 = @splat('a');
    const name = label ++ "." ++ label ++ "." ++ label ++ "." ++ label;
    try std.testing.expectEqual(@as(usize, 255), name.len);
    try std.testing.expectError(error.NameTooLong, build(gpa, .{ .name = name, .kind = .a }, 1));
}

test "the longest name DNS does allow is still built" {
    const gpa = std.testing.allocator;
    // 253 bytes of text is 255 on the wire: the real maximum, and it must not be refused.
    const label: [63]u8 = @splat('a');
    const short: [61]u8 = @splat('a');
    const name = label ++ "." ++ label ++ "." ++ label ++ "." ++ short;
    try std.testing.expectEqual(@as(usize, 253), name.len);
    const packet = try build(gpa, .{ .name = name, .kind = .a }, 1);
    defer gpa.free(packet);
    try std.testing.expect(packet.len > 255);
}

test "a name running past its record's declared length is refused" {
    // A CNAME whose RDLENGTH says one byte but whose rdata is a two-byte compression pointer. Reading the name
    // without checking where it ended takes a byte that belongs to whatever follows this record.
    const packet = [_]u8{
        0x00, 0x01, 0x81, 0x80, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, // header
        0x01, 'a',  0x00, // question name "a"
        0x00, 0x05, 0x00, 0x01, // type CNAME, class IN
        0xc0, 0x0c, // answer name: pointer to the question's name
        0x00, 0x05, 0x00, 0x01, // type CNAME, class IN
        0x00, 0x00, 0x00, 0x3c, // ttl 60
        0x00, 0x01, // RDLENGTH: one byte
        0xc0, 0x0c, // ...but two bytes of pointer sit here
    };
    try std.testing.expectError(error.BadRecord, parse(std.testing.allocator, &packet));
}
