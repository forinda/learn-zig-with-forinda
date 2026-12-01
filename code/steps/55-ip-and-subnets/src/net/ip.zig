//! IPv4 addresses, subnets and headers, by hand: an address is 32 bits, a subnet is a prefix of them, and a packet
//! starts with a 20-byte header saying where it's from and where it's going.

const std = @import("std");

// #region address
/// "192.168.1.37" as the 32-bit number it is: the four bytes, biggest first (0xC0A80125).
pub fn parseIp4(text: []const u8) error{BadAddress}!u32 {
    var address: u32 = 0;
    var parts = std.mem.splitScalar(u8, text, '.');
    for (0..4) |_| {
        const part = parts.next() orelse return error.BadAddress;
        if (part.len == 0 or part.len > 3) return error.BadAddress;
        const byte = std.fmt.parseInt(u8, part, 10) catch return error.BadAddress; // 256 doesn't fit a u8
        address = (address << 8) | byte;
    }
    if (parts.next() != null) return error.BadAddress;
    return address;
}

/// The number as four bytes again, "dotted quad", for printing with {f}: `w.print("{f}", .{dotted(address)})`.
pub fn dotted(address: u32) Dotted {
    return .{ .address = address };
}

pub const Dotted = struct {
    address: u32,

    /// Called by print for {f}.
    pub fn format(d: Dotted, w: *std.Io.Writer) std.Io.Writer.Error!void {
        const a = d.address;
        try w.print("{d}.{d}.{d}.{d}", .{ a >> 24, (a >> 16) & 0xff, (a >> 8) & 0xff, a & 0xff });
    }
};
// #endregion address

// #region subnet
/// An address and a prefix length: "192.168.1.37/24" means the first 24 bits name the network, the last 8 the host.
pub const Subnet = struct {
    address: u32,
    prefix: u6, // 0 to 32

    pub fn parse(text: []const u8) !Subnet {
        const slash = std.mem.indexOfScalar(u8, text, '/') orelse return .{ .address = try parseIp4(text), .prefix = 32 };
        const prefix = std.fmt.parseInt(u6, text[slash + 1 ..], 10) catch return error.BadPrefix;
        if (prefix > 32) return error.BadPrefix;
        return .{ .address = try parseIp4(text[0..slash]), .prefix = prefix };
    }

    /// `prefix` one-bits, then zeros: /24 is 0xFFFFFF00, 255.255.255.0.
    pub fn mask(net: Subnet) u32 {
        if (net.prefix == 0) return 0; // shifting a u32 by 32 isn't allowed: a /0 is its own case
        return ~@as(u32, 0) << @intCast(32 - @as(u32, net.prefix));
    }

    /// The network's own address: the host bits all zero.
    pub fn network(net: Subnet) u32 {
        return net.address & net.mask();
    }

    /// The last address: the host bits all one. A packet sent here goes to every host on the network.
    pub fn broadcast(net: Subnet) u32 {
        return net.network() | ~net.mask();
    }

    pub fn firstHost(net: Subnet) u32 {
        return if (net.prefix >= 31) net.network() else net.network() + 1;
    }

    pub fn lastHost(net: Subnet) u32 {
        return if (net.prefix >= 31) net.broadcast() else net.broadcast() - 1;
    }

    /// Addresses a host can have: all of them but the network and broadcast addresses (a /31 or /32 has no such pair).
    pub fn hostCount(net: Subnet) u64 {
        const all = @as(u64, 1) << @intCast(32 - @as(u32, net.prefix));
        return if (net.prefix >= 31) all else all - 2;
    }

    /// Whether `address` is on this network: the same bits under the mask.
    pub fn contains(net: Subnet, address: u32) bool {
        return address & net.mask() == net.network();
    }
};

/// What sort of address this is: one of the ranges set aside, or public (routed across the internet).
pub fn kind(address: u32) []const u8 {
    const special = [_]struct { net: Subnet, name: []const u8 }{
        .{ .net = .{ .address = 0x0A000000, .prefix = 8 }, .name = "private (10.0.0.0/8)" },
        .{ .net = .{ .address = 0xAC100000, .prefix = 12 }, .name = "private (172.16.0.0/12)" },
        .{ .net = .{ .address = 0xC0A80000, .prefix = 16 }, .name = "private (192.168.0.0/16)" },
        .{ .net = .{ .address = 0x7F000000, .prefix = 8 }, .name = "loopback (127.0.0.0/8)" },
        .{ .net = .{ .address = 0xA9FE0000, .prefix = 16 }, .name = "link-local (169.254.0.0/16)" },
    };
    for (special) |s| if (s.net.contains(address)) return s.name;
    return "public";
}
// #endregion subnet

// #region header
/// What an IPv4 packet carries: the protocol number in its header says which.
pub const Protocol = enum(u8) { icmp = 1, tcp = 6, udp = 17, _ };

/// The fields of an IPv4 header that matter here. The header is 20 bytes (more with options), big-endian.
pub const Header = struct {
    version: u4,
    header_bytes: u8, // IHL: the header's length in 4-byte words, times 4
    total_length: u16, // the whole packet: header and data
    ttl: u8, // time to live: each router takes one off, and drops the packet at 0
    protocol: Protocol,
    source: u32,
    destination: u32,

    pub fn parse(bytes: []const u8) !Header {
        if (bytes.len < 20) return error.TooShort;
        const header: Header = .{
            .version = @intCast(bytes[0] >> 4), // the high 4 bits of the first byte
            .header_bytes = (bytes[0] & 0x0f) * 4, // the low 4 bits
            .total_length = std.mem.readInt(u16, bytes[2..4], .big),
            .ttl = bytes[8],
            .protocol = @fromBackingInt(@intCast(bytes[9])),
            .source = std.mem.readInt(u32, bytes[12..16], .big),
            .destination = std.mem.readInt(u32, bytes[16..20], .big),
        };
        if (header.version != 4 or header.header_bytes < 20 or bytes.len < header.header_bytes) return error.NotIpv4;
        if (checksum(bytes[0..header.header_bytes]) != 0) return error.BadChecksum;
        return header;
    }
};

/// The Internet checksum (RFC 1071): add the bytes as 16-bit big-endian numbers, fold the carries back in, and flip
/// every bit. Over a header that includes its own checksum, a correct one gives 0.
pub fn checksum(bytes: []const u8) u16 {
    var sum: u32 = 0;
    var i: usize = 0;
    while (i + 1 < bytes.len) : (i += 2) sum += std.mem.readInt(u16, bytes[i..][0..2], .big);
    if (i < bytes.len) sum += @as(u32, bytes[i]) << 8; // an odd byte at the end
    while (sum >> 16 != 0) sum = (sum & 0xffff) + (sum >> 16); // carries go back in at the bottom
    return ~@as(u16, @intCast(sum));
}
// #endregion header

// #region tests
test "an address is four bytes, read as one 32-bit number" {
    try std.testing.expectEqual(@as(u32, 0xC0A80125), try parseIp4("192.168.1.37"));
    try std.testing.expectError(error.BadAddress, parseIp4("192.168.1"));
    try std.testing.expectError(error.BadAddress, parseIp4("192.168.1.256"));
    try std.testing.expectError(error.BadAddress, parseIp4("192.168.01.1x"));
    var buf: [16]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try w.print("{f}", .{dotted(0xC0A80125)});
    try std.testing.expectEqualStrings("192.168.1.37", w.buffered());
}

test "a /24: its mask, network, broadcast and hosts" {
    const net = try Subnet.parse("192.168.1.37/24");
    try std.testing.expectEqual(@as(u32, 0xFFFFFF00), net.mask());
    try std.testing.expectEqual(try parseIp4("192.168.1.0"), net.network());
    try std.testing.expectEqual(try parseIp4("192.168.1.255"), net.broadcast());
    try std.testing.expectEqual(try parseIp4("192.168.1.1"), net.firstHost());
    try std.testing.expectEqual(try parseIp4("192.168.1.254"), net.lastHost());
    try std.testing.expectEqual(@as(u64, 254), net.hostCount());
}

test "prefixes that aren't whole bytes, and the edges" {
    const net = try Subnet.parse("10.20.30.40/20");
    try std.testing.expectEqual(try parseIp4("10.20.16.0"), net.network());
    try std.testing.expectEqual(try parseIp4("10.20.31.255"), net.broadcast());
    try std.testing.expectEqual(@as(u64, 4094), net.hostCount());
    try std.testing.expectEqual(@as(u32, 0), (try Subnet.parse("0.0.0.0/0")).mask()); // everything
    try std.testing.expectEqual(@as(u64, 1), (try Subnet.parse("10.0.0.1/32")).hostCount()); // one address
    try std.testing.expectEqual(@as(u64, 2), (try Subnet.parse("10.0.0.0/31")).hostCount()); // a point-to-point link
    try std.testing.expectError(error.BadPrefix, Subnet.parse("10.0.0.0/33"));
}

test "is this address in that subnet?" {
    const home = try Subnet.parse("192.168.1.0/24");
    try std.testing.expect(home.contains(try parseIp4("192.168.1.200")));
    try std.testing.expect(!home.contains(try parseIp4("192.168.2.1")));
}

test "private and special ranges" {
    try std.testing.expectEqualStrings("private (10.0.0.0/8)", kind(try parseIp4("10.1.2.3")));
    try std.testing.expectEqualStrings("private (172.16.0.0/12)", kind(try parseIp4("172.31.255.1")));
    try std.testing.expectEqualStrings("public", kind(try parseIp4("172.32.0.1")));
    try std.testing.expectEqualStrings("loopback (127.0.0.0/8)", kind(try parseIp4("127.0.0.1")));
    try std.testing.expectEqualStrings("public", kind(try parseIp4("8.8.8.8")));
}

/// A real IPv4 header (the worked example on Wikipedia's "IPv4 header checksum" page): 192.168.0.1 to 192.168.0.199.
const sample_header = [20]u8{ 0x45, 0x00, 0x00, 0x73, 0x00, 0x00, 0x40, 0x00, 0x40, 0x11, 0xb8, 0x61, 0xc0, 0xa8, 0x00, 0x01, 0xc0, 0xa8, 0x00, 0xc7 };

test "an IPv4 header, decoded field by field" {
    const header = try Header.parse(&sample_header);
    try std.testing.expectEqual(@as(u4, 4), header.version);
    try std.testing.expectEqual(@as(u16, 115), header.total_length);
    try std.testing.expectEqual(@as(u8, 64), header.ttl);
    try std.testing.expectEqual(Protocol.udp, header.protocol);
    try std.testing.expectEqual(try parseIp4("192.168.0.1"), header.source);
    try std.testing.expectEqual(try parseIp4("192.168.0.199"), header.destination);
}

test "the header checksum: a good header sums to zero, a damaged one doesn't" {
    try std.testing.expectEqual(@as(u16, 0), checksum(&sample_header));
    var damaged = sample_header;
    damaged[8] = 0x3f; // the TTL, one less, as a router would leave it without fixing the checksum
    try std.testing.expectError(error.BadChecksum, Header.parse(&damaged));
}
// #endregion tests
