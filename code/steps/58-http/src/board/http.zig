//! HTTP/1.1 by hand: the request line and headers, as text. std.http.Server does this for the board; this file shows
//! what it does, and the tests pin it down.
//!
//!     GET /leaderboard.json HTTP/1.1\r\n
//!     Host: 127.0.0.1:8080\r\n
//!     \r\n

const std = @import("std");

// #region parse
pub const RequestLine = struct { method: []const u8, target: []const u8, version: []const u8 };
pub const Header = struct { name: []const u8, value: []const u8 };

/// "GET /path HTTP/1.1": exactly three words, separated by single spaces.
pub fn parseRequestLine(line: []const u8) error{BadRequestLine}!RequestLine {
    var words = std.mem.splitScalar(u8, line, ' ');
    const method = words.next() orelse return error.BadRequestLine;
    const target = words.next() orelse return error.BadRequestLine;
    const version = words.next() orelse return error.BadRequestLine;
    if (words.next() != null or method.len == 0 or target.len == 0) return error.BadRequestLine;
    if (!std.mem.startsWith(u8, version, "HTTP/")) return error.BadRequestLine;
    return .{ .method = method, .target = target, .version = version };
}

/// "Name: value". Header names are case-insensitive (compare them with std.ascii.eqlIgnoreCase).
pub fn parseHeader(line: []const u8) error{BadHeader}!Header {
    const colon = std.mem.indexOfScalar(u8, line, ':') orelse return error.BadHeader;
    if (colon == 0) return error.BadHeader;
    return .{ .name = line[0..colon], .value = std.mem.trim(u8, line[colon + 1 ..], " \t") };
}

pub const Head = struct { line: RequestLine, headers: []Header };

/// Reads a request's head from `r`: the request line, then one header per line until an empty line, each ending in
/// "\r\n". The whole head is read into `r`'s buffer before any of it is sliced: a reader may move its buffered bytes
/// when it reads more, and a slice taken before that would point at the wrong bytes. A head bigger than the buffer
/// is error.StreamTooLong: refused, not grown.
pub fn readHead(r: *std.Io.Reader, headers: []Header) !Head {
    const end = while (true) {
        if (std.mem.indexOf(u8, r.buffered(), "\r\n\r\n")) |i| break i + 4;
        if (r.bufferedLen() == r.buffer.len) return error.StreamTooLong;
        try r.fillMore();
    };
    const text = r.buffered()[0..end];
    r.toss(end); // the head is ours now; what follows (a body) stays for the next reader
    var lines = std.mem.splitSequence(u8, text[0 .. end - 4], "\r\n");
    const line = try parseRequestLine(lines.first());
    var count: usize = 0;
    while (lines.next()) |header_line| {
        if (count == headers.len) return error.TooManyHeaders;
        headers[count] = try parseHeader(header_line);
        count += 1;
    }
    return .{ .line = line, .headers = headers[0..count] };
}
// #endregion parse

// #region tests
test "a request line: method, target, version" {
    const line = try parseRequestLine("GET /leaderboard.json HTTP/1.1");
    try std.testing.expectEqualStrings("GET", line.method);
    try std.testing.expectEqualStrings("/leaderboard.json", line.target);
    try std.testing.expectEqualStrings("HTTP/1.1", line.version);
}

test "a request line that isn't one" {
    try std.testing.expectError(error.BadRequestLine, parseRequestLine("GET /"));
    try std.testing.expectError(error.BadRequestLine, parseRequestLine("hello there friend"));
    try std.testing.expectError(error.BadRequestLine, parseRequestLine("GET / HTTP/1.1 extra"));
}

test "a header: a name, a colon, a value with its spaces trimmed" {
    const header = try parseHeader("Content-Type:   text/html  ");
    try std.testing.expectEqualStrings("Content-Type", header.name);
    try std.testing.expectEqualStrings("text/html", header.value);
    try std.testing.expectError(error.BadHeader, parseHeader("no colon here"));
    try std.testing.expectError(error.BadHeader, parseHeader(": no name"));
}

test "a whole head: the request line, then headers until an empty line" {
    var r: std.Io.Reader = .fixed("GET / HTTP/1.1\r\nHost: x\r\nAccept: */*\r\n\r\nbody");
    var headers: [8]Header = undefined;
    const head = try readHead(&r, &headers);
    try std.testing.expectEqualStrings("/", head.line.target);
    try std.testing.expectEqual(@as(usize, 2), head.headers.len);
    try std.testing.expectEqualStrings("*/*", head.headers[1].value);
    try std.testing.expectEqualStrings("body", try r.peek(4)); // the body is left for whoever reads it
}

test "a head that doesn't end within the buffer is refused, not grown" {
    // A fixed reader's buffer is all it has: no blank line in it means the head is bigger than the buffer.
    var r: std.Io.Reader = .fixed("GET / HTTP/1.1\r\nX-Big: xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\r\n");
    var headers: [8]Header = undefined;
    try std.testing.expectError(error.StreamTooLong, readHead(&r, &headers));
}
// #endregion tests
