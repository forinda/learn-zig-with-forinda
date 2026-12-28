//! HPACK: the header compression HTTP/2 uses, which is mostly a pair of tables.
//!
//! HTTP headers repeat. Every request on a connection sends much the same set, and in HTTP/1.1 every one of them
//! was sent again in full as text. HPACK replaces a header with a number where it can.

const std = @import("std");
const Allocator = std.mem.Allocator;

/// One header: its name and its value.
pub const HeaderField = struct {
    name: []const u8,
    value: []const u8,
};

test "a static table index gives the header the RFC assigns it" {
    var table: Table = .init(std.testing.allocator);
    defer table.deinit();
    const method = try table.get(2);
    try std.testing.expectEqualStrings(":method", method.name);
    try std.testing.expectEqualStrings("GET", method.value);
    const status = try table.get(8);
    try std.testing.expectEqualStrings(":status", status.name);
    try std.testing.expectEqualStrings("200", status.value);
}

test "an index never inserted is an error" {
    var table: Table = .init(std.testing.allocator);
    defer table.deinit();
    // 62 is the first dynamic slot, and nothing has been inserted.
    try std.testing.expectError(error.BadIndex, table.get(62));
    try std.testing.expectError(error.BadIndex, table.get(0));
}

test "a dynamic insert is found at the bottom of the table" {
    var table: Table = .init(std.testing.allocator);
    defer table.deinit();
    try table.insert(.{ .name = "x-trace", .value = "abc123" });
    const found = try table.get(62);
    try std.testing.expectEqualStrings("x-trace", found.name);
    try std.testing.expectEqualStrings("abc123", found.value);
    // A second insert takes 62 and pushes the first to 63: newest first.
    try table.insert(.{ .name = "x-user", .value = "7" });
    try std.testing.expectEqualStrings("x-user", (try table.get(62)).name);
    try std.testing.expectEqualStrings("x-trace", (try table.get(63)).name);
}

test "a header whose name comes from the entry being evicted survives the eviction" {
    // HPACK's commonest insert names an existing header and gives it a new value, so the name handed to insert
    // points into the table's own storage - at the entry this insert is about to evict.
    var table: Table = .init(std.testing.allocator);
    defer table.deinit();
    table.capacity = 130;
    try table.insert(.{ .name = "x-trace", .value = "first" });
    try table.insert(.{ .name = "x-user", .value = "second" });
    const oldest = try table.get(63); // x-trace, the next to go
    try table.insert(.{ .name = oldest.name, .value = "third" });
    try std.testing.expectEqualStrings("x-trace", (try table.get(62)).name);
    try std.testing.expectEqualStrings("third", (try table.get(62)).value);
}

test "the oldest entries are dropped when the table runs out of room" {
    var table: Table = .init(std.testing.allocator);
    defer table.deinit();
    table.capacity = 130; // each entry below costs 10 + 20 + 32 = 62: room for two, not three
    try table.insert(.{ .name = "aaaaaaaaaa", .value = "aaaaaaaaaaaaaaaaaaaa" }); // 32 + 30 = 62
    try table.insert(.{ .name = "bbbbbbbbbb", .value = "bbbbbbbbbbbbbbbbbbbb" });
    try std.testing.expectEqual(@as(usize, 2), table.entries.items.len);
    try table.insert(.{ .name = "cccccccccc", .value = "cccccccccccccccccccc" });
    // The newest two survive; the first is gone.
    try std.testing.expectEqual(@as(usize, 2), table.entries.items.len);
    try std.testing.expectEqualStrings("cccccccccc", (try table.get(62)).name);
    try std.testing.expectEqualStrings("bbbbbbbbbb", (try table.get(63)).name);
}

// #region table
/// The 61 headers every HTTP/2 connection starts knowing, from RFC 7541's static table. A request that is
/// entirely `:method GET`, `:scheme https`, `:path /` and `:authority ...` costs a handful of bytes.
const static_table = [_]HeaderField{
    .{ .name = ":authority", .value = "" },
    .{ .name = ":method", .value = "GET" },
    .{ .name = ":method", .value = "POST" },
    .{ .name = ":path", .value = "/" },
    .{ .name = ":path", .value = "/index.html" },
    .{ .name = ":scheme", .value = "http" },
    .{ .name = ":scheme", .value = "https" },
    .{ .name = ":status", .value = "200" },
    .{ .name = ":status", .value = "204" },
    .{ .name = ":status", .value = "206" },
    .{ .name = ":status", .value = "304" },
    .{ .name = ":status", .value = "400" },
    .{ .name = ":status", .value = "404" },
    .{ .name = ":status", .value = "500" },
    .{ .name = "accept-charset", .value = "" },
    .{ .name = "accept-encoding", .value = "gzip, deflate" },
    .{ .name = "accept-language", .value = "" },
    .{ .name = "accept-ranges", .value = "" },
    .{ .name = "accept", .value = "" },
    .{ .name = "access-control-allow-origin", .value = "" },
    .{ .name = "age", .value = "" },
    .{ .name = "allow", .value = "" },
    .{ .name = "authorization", .value = "" },
    .{ .name = "cache-control", .value = "" },
    .{ .name = "content-disposition", .value = "" },
    .{ .name = "content-encoding", .value = "" },
    .{ .name = "content-language", .value = "" },
    .{ .name = "content-length", .value = "" },
    .{ .name = "content-location", .value = "" },
    .{ .name = "content-range", .value = "" },
    .{ .name = "content-type", .value = "" },
    .{ .name = "cookie", .value = "" },
    .{ .name = "date", .value = "" },
    .{ .name = "etag", .value = "" },
    .{ .name = "expect", .value = "" },
    .{ .name = "expires", .value = "" },
    .{ .name = "from", .value = "" },
    .{ .name = "host", .value = "" },
    .{ .name = "if-match", .value = "" },
    .{ .name = "if-modified-since", .value = "" },
    .{ .name = "if-none-match", .value = "" },
    .{ .name = "if-range", .value = "" },
    .{ .name = "if-unmodified-since", .value = "" },
    .{ .name = "last-modified", .value = "" },
    .{ .name = "link", .value = "" },
    .{ .name = "location", .value = "" },
    .{ .name = "max-forwards", .value = "" },
    .{ .name = "proxy-authenticate", .value = "" },
    .{ .name = "proxy-authorization", .value = "" },
    .{ .name = "range", .value = "" },
    .{ .name = "referer", .value = "" },
    .{ .name = "refresh", .value = "" },
    .{ .name = "retry-after", .value = "" },
    .{ .name = "server", .value = "" },
    .{ .name = "set-cookie", .value = "" },
    .{ .name = "strict-transport-security", .value = "" },
    .{ .name = "transfer-encoding", .value = "" },
    .{ .name = "user-agent", .value = "" },
    .{ .name = "vary", .value = "" },
    .{ .name = "via", .value = "" },
    .{ .name = "www-authenticate", .value = "" },
};

/// An entry's cost against the table's capacity: its bytes plus 32, the allowance RFC 7541 sets for the
/// bookkeeping around it. Without that allowance a table could be filled with empty headers for nothing.
const entry_overhead = 32;

/// The static table, and the entries this connection has added.
///
/// Indices run from 1: 1 to 61 are the static table, and 62 upward are the dynamic entries, newest first. The two
/// tables share one numbering, which is why a dynamic entry's index changes as more arrive.
pub const Table = struct {
    gpa: Allocator,
    entries: std.ArrayList(HeaderField),
    /// How many bytes of entries may be kept. A sender and a receiver must agree on this or they decode
    /// different headers from the same bytes.
    capacity: usize = 4096,
    size: usize = 0,

    pub fn init(gpa: Allocator) Table {
        return .{ .gpa = gpa, .entries = .empty };
    }

    pub fn deinit(table: *Table) void {
        for (table.entries.items) |entry| table.free(entry);
        table.entries.deinit(table.gpa);
        table.* = undefined;
    }

    fn free(table: *Table, entry: HeaderField) void {
        table.gpa.free(entry.name);
        table.gpa.free(entry.value);
    }

    /// The header at `index`, or `error.BadIndex`.
    ///
    /// An index is a number the sender chose, and a stream must fail rather than read a slot that was never
    /// filled: both ends keep their own copy of this table, and a receiver that invents an entry for an index it
    /// does not have decodes every later header differently from the sender.
    pub fn get(table: *const Table, index: usize) !HeaderField {
        if (index == 0) return error.BadIndex; // zero is not an index in HPACK
        if (index <= static_table.len) return static_table[index - 1];
        const at = index - static_table.len - 1;
        if (at >= table.entries.items.len) return error.BadIndex;
        return table.entries.items[at];
    }

    /// Adds a header at the front, dropping the oldest while the table is over capacity.
    pub fn insert(table: *Table, entry: HeaderField) !void {
        const cost = entry.name.len + entry.value.len + entry_overhead;
        // An entry bigger than the whole table empties it and is not kept: the specification says so explicitly,
        // which is friendlier than it sounds, since the alternative is an error in the middle of a header block.
        if (cost > table.capacity) {
            while (table.entries.items.len > 0) table.dropOldest();
            return;
        }
        // Copy first, evict second. HPACK's commonest insert names a header already in the table and gives it a
        // new value, so these slices can point into the very entry the eviction is about to free - and reading
        // them afterwards hands the table a few bytes of freed memory under a name that looks right.
        const name = try table.gpa.dupe(u8, entry.name);
        errdefer table.gpa.free(name);
        const value = try table.gpa.dupe(u8, entry.value);
        errdefer table.gpa.free(value);
        while (table.size + cost > table.capacity) table.dropOldest();
        try table.entries.insert(table.gpa, 0, .{ .name = name, .value = value });
        table.size += cost;
    }

    fn dropOldest(table: *Table) void {
        const last = table.entries.pop() orelse return;
        table.size -= last.name.len + last.value.len + entry_overhead;
        table.free(last);
    }
};
// #endregion table
