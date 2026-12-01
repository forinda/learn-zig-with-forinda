//! The board's web side: HTTP requests, answered with std.http.Server.

const std = @import("std");
const net = std.Io.net;
const results = @import("sim").results;
const Shared = @import("main.zig").Shared;

// #region serve
/// One browser connection: requests, answered one after another until the browser closes or goes quiet.
pub fn serveHttp(io: std.Io, gpa: std.mem.Allocator, shared: *Shared, stream: net.Stream, idle: std.Io.Duration) void {
    defer stream.close(io);
    var read_buf: [4096]u8 = undefined; // the biggest request head we accept
    var write_buf: [4096]u8 = undefined;
    var reader = stream.reader(io, &read_buf);
    var writer = stream.writer(io, &write_buf);
    var http: std.http.Server = .init(&reader.interface, &writer.interface);
    while (true) {
        var request = receiveHead(io, &http, idle) catch |e| {
            if (e == error.HttpHeadersInvalid) { // not HTTP at all: say so, the one thing we can still say
                writer.interface.writeAll("HTTP/1.1 400 Bad Request\r\ncontent-length: 0\r\nconnection: close\r\n\r\n") catch {};
                writer.interface.flush() catch {};
            }
            return; // closed, idle, too big, or the server is stopping
        };
        respond(gpa, io, shared, &request) catch return;
        if (!request.head.keep_alive) return;
    }
}

/// The next request's head, or error.Idle: the same race as the line protocol's, reading against sleeping.
fn receiveHead(io: std.Io, http: *std.http.Server, idle: std.Io.Duration) !std.http.Server.Request {
    const Race = union(enum) {
        head: std.http.Server.ReceiveHeadError!std.http.Server.Request,
        timeout: std.Io.Cancelable!void,
    };
    var buf: [2]Race = undefined;
    var race: std.Io.Select(Race) = .init(io, &buf);
    defer while (race.cancel()) |_| {};
    try race.concurrent(.head, std.http.Server.receiveHead, .{http});
    try race.concurrent(.timeout, std.Io.sleep, .{ io, idle, .awake });
    return switch (try race.await()) {
        .head => |head| head,
        .timeout => error.Idle,
    };
}
// #endregion serve

// #region routes
/// GET / is the leaderboard as a web page, GET /leaderboard.json the same as JSON; anything else is 404 or 405.
fn respond(gpa: std.mem.Allocator, io: std.Io, shared: *Shared, request: *std.http.Server.Request) !void {
    if (request.head.method != .GET) {
        return request.respond("only GET here\n", .{ .status = .method_not_allowed, .keep_alive = false });
    }
    const path = request.head.target[0 .. std.mem.indexOfScalar(u8, request.head.target, '?') orelse request.head.target.len];
    const Page = enum { html, json };
    const page: Page = if (std.mem.eql(u8, path, "/")) .html else if (std.mem.eql(u8, path, "/leaderboard.json")) .json else {
        return request.respond("not found\n", .{ .status = .not_found });
    };
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var body: std.Io.Writer.Allocating = .init(arena);
    {
        try shared.mutex.lock(io); // the database, one task at a time
        defer shared.mutex.unlock(io);
        const board = try Board.load(arena, shared.db);
        switch (page) {
            .html => try board.writeHtml(&body.writer),
            .json => try std.json.Stringify.value(board, .{}, &body.writer),
        }
    }
    const content_type = switch (page) {
        .html => "text/html; charset=utf-8",
        .json => "application/json",
    };
    try request.respond(body.written(), .{ .extra_headers = &.{.{ .name = "content-type", .value = content_type }} });
}
// #endregion routes

// #region board
/// What the pages show: wins per rider, and each course's fastest five.
const Board = struct {
    wins: []const results.Wins,
    courses: []const CourseTop,

    const CourseTop = struct { course: []const u8, fastest: []const results.Time };

    fn load(arena: std.mem.Allocator, db: results.Db) !Board {
        const names = try results.courses(db, arena);
        const tops = try arena.alloc(CourseTop, names.len);
        for (tops, names) |*top, name| top.* = .{ .course = name, .fastest = try results.fastest(db, arena, name, 5) };
        return .{ .wins = try results.winsPerRider(db, arena), .courses = tops };
    }

    fn writeHtml(board: Board, w: *std.Io.Writer) !void {
        try w.writeAll("<!doctype html><meta charset=utf-8><title>Tour board</title><h1>Tour board</h1>\n");
        try w.writeAll("<h2>Wins</h2><table>\n");
        for (board.wins) |row| {
            try w.writeAll("<tr><td>");
            try writeEscaped(w, row.rider); // a rider's name comes from a player: never trust it as HTML
            try w.print("</td><td>{d}</td></tr>\n", .{row.wins});
        }
        try w.writeAll("</table>\n");
        for (board.courses) |top| {
            try w.writeAll("<h2>");
            try writeEscaped(w, top.course);
            try w.writeAll("</h2><ol>\n");
            for (top.fastest) |row| {
                try w.print("<li>{d}:{d:0>2} ", .{ row.time_s / 60, row.time_s % 60 });
                try writeEscaped(w, row.rider);
                try w.writeAll("</li>\n");
            }
            try w.writeAll("</ol>\n");
        }
    }
};

/// Text as HTML: the five characters that mean something in HTML written as entities, so text is only ever text.
pub fn writeEscaped(w: *std.Io.Writer, text: []const u8) !void {
    for (text) |c| switch (c) {
        '<' => try w.writeAll("&lt;"),
        '>' => try w.writeAll("&gt;"),
        '&' => try w.writeAll("&amp;"),
        '"' => try w.writeAll("&quot;"),
        '\'' => try w.writeAll("&#39;"),
        else => try w.writeByte(c),
    };
}
// #endregion board

// #region tests
test "text from players is escaped in HTML" {
    var buf: [128]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeEscaped(&w, "<script>alert('Heap & co')</script>");
    try std.testing.expectEqualStrings("&lt;script&gt;alert(&#39;Heap &amp; co&#39;)&lt;/script&gt;", w.buffered());
}
// #endregion tests
