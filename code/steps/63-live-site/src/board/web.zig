//! The board's web side: HTTP requests, answered with std.http.Server.

const std = @import("std");
const net = std.Io.net;
const results = @import("sim").results;
const Shared = @import("main.zig").Shared;
const ws = @import("ws.zig");
const engine = @import("sio/engine.zig");
const sio = @import("sio/socket.zig");
const Events = @import("events.zig").Events;
const sim = @import("sim");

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
        if (std.mem.startsWith(u8, request.head.target, "/socket.io/")) { // Engine.IO from here on, or a 400
            socketIo(io, gpa, shared, &request) catch {};
            return;
        }
        if (std.mem.startsWith(u8, request.head.target, "/live")) { // the connection becomes a WebSocket, or ends
            live(io, shared, &request) catch {};
            return;
        }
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

/// GET /live: the WebSocket handshake, written by hand, then a race streamed a second at a time as text frames.
fn live(io: std.Io, shared: *Shared, request: *std.http.Server.Request) !void {
    try upgrade(request);
    try streamRace(io, request.server.out, seedOf(io, request.head.target), shared.tick);
}

/// The WebSocket handshake (step 59), for any route: the 101, or a 400 and error.NotWebSocket.
fn upgrade(request: *std.http.Server.Request) !void {
    var key: ?[]const u8 = null;
    var wants_websocket = false;
    var headers = request.iterateHeaders();
    while (headers.next()) |h| {
        if (std.ascii.eqlIgnoreCase(h.name, "sec-websocket-key")) key = h.value;
        if (std.ascii.eqlIgnoreCase(h.name, "upgrade") and std.ascii.eqlIgnoreCase(h.value, "websocket")) wants_websocket = true;
    }
    if (key == null or !wants_websocket) {
        try request.respond("this address speaks WebSocket\n", .{ .status = .bad_request, .keep_alive = false });
        return error.NotWebSocket;
    }
    var accept_buf: [28]u8 = undefined;
    const out = request.server.out; // from here on, bytes go straight to the connection: no more HTTP
    try out.print("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n" ++
        "Sec-WebSocket-Accept: {s}\r\n\r\n", .{ws.acceptKey(key.?, &accept_buf)});
    try out.flush();
}

/// /socket.io/?EIO=4&transport=websocket: Engine.IO, version 4, over a WebSocket (the only transport here).
fn socketIo(io: std.Io, gpa: std.mem.Allocator, shared: *Shared, request: *std.http.Server.Request) !void {
    const target = request.head.target;
    const query = target[(std.mem.indexOfScalar(u8, target, '?') orelse target.len - 1) + 1 ..];
    var eio4 = false;
    var websocket = false;
    var params = std.mem.splitScalar(u8, query, '&');
    while (params.next()) |param| {
        if (std.mem.eql(u8, param, "EIO=4")) eio4 = true;
        if (std.mem.eql(u8, param, "transport=websocket")) websocket = true;
    }
    if (!eio4 or !websocket) {
        return request.respond("this server speaks Engine.IO 4 over WebSocket only\n", .{ .status = .bad_request, .keep_alive = false });
    }
    try upgrade(request);
    // Two layers, one connection: Engine.IO underneath, a Socket.IO socket on top, handlers from events.zig.
    var conn: engine.Conn = .init(io, request.server.out);
    var socket: sio.Socket = .{ .conn = &conn, .gpa = gpa, .sid = engine.newSid(io), .app = shared };
    conn.context = &socket;
    defer shared.hub.leaveAll(&socket); // out of every room before `socket` goes: nothing broadcasts to it after
    try engine.serve(&conn, request.server.reader.in, shared.engine, sio.Server(Events).onMessage);
}

/// ?seed=N in the address, or a fresh one.
fn seedOf(io: std.Io, target: []const u8) u64 {
    const query = target[(std.mem.indexOfScalar(u8, target, '?') orelse return fresh(io)) + 1 ..];
    if (!std.mem.startsWith(u8, query, "seed=")) return fresh(io);
    return std.fmt.parseInt(u64, query["seed=".len..], 10) catch fresh(io);
}

fn fresh(io: std.Io) u64 {
    var bytes: [8]u8 = undefined;
    io.random(&bytes);
    return std.mem.readInt(u64, &bytes, .little);
}

/// A race on Compile Pass from `seed`, every rider on the computer: each second of it, every rider's position as a
/// JSON text frame, `tick` apart; then the winner, and a close frame.
fn streamRace(io: std.Io, out: *std.Io.Writer, seed: u64, tick: std.Io.Duration) !void {
    var field: [8]sim.race.Rider = undefined;
    var race = sim.race.Race.init(&field, sim.course.compile_pass, &sim.race.field_speeds_mps, &sim.race.field_climb_mps);
    var prng: std.Random.DefaultPrng = .init(seed);
    race.applyForm(prng.random());
    race.chance = prng.random();
    for (race.riders) |*rider| rider.computer = true;
    var events: [16]sim.race.Event = undefined;
    var json_buf: [512]u8 = undefined;
    while (!race.done()) {
        _ = race.step(&events);
        var json: std.Io.Writer = .fixed(&json_buf);
        try json.print("{{\"clock\":{d},\"riders\":[", .{race.clock_s});
        for (race.riders, 0..) |rider, i| {
            try json.print("{s}{{\"name\":\"{c}\",\"m\":{d:.1}}}", .{ if (i > 0) "," else "", rider.name, rider.position_m });
        }
        try json.writeAll("]}");
        try ws.writeFrame(out, .text, json.buffered());
        try out.flush(); // a frame is sent when it's flushed: one a tick
        try io.sleep(tick, .awake);
    }
    var json: std.Io.Writer = .fixed(&json_buf);
    try json.print("{{\"winner\":\"{c}\",\"clock\":{d}}}", .{ race.winner orelse '?', race.clock_s });
    try ws.writeFrame(out, .text, json.buffered());
    try ws.writeFrame(out, .close, &.{ 0x03, 0xe8 }); // 1000: a normal close
    try out.flush();
}

/// What the pages show: wins per rider, and each course's fastest five.
pub const Board = struct {
    wins: []const results.Wins,
    courses: []const CourseTop,

    const CourseTop = struct { course: []const u8, fastest: []const results.Time };

    pub fn load(arena: std.mem.Allocator, db: results.Db) !Board {
        const names = try results.courses(db, arena);
        const tops = try arena.alloc(CourseTop, names.len);
        for (tops, names) |*top, name| top.* = .{ .course = name, .fastest = try results.fastest(db, arena, name, 5) };
        return .{ .wins = try results.winsPerRider(db, arena), .courses = tops };
    }

    fn writeHtml(board: Board, w: *std.Io.Writer) !void {
        try w.writeAll("<!doctype html><meta charset=utf-8><title>Tour board</title><h1>Tour board</h1>\n");
        try w.writeAll(live_view);
        try w.writeAll("<div id=board><h2>Wins</h2><table>\n");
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
        try w.writeAll("</div>\n");
    }
};

// #region page
/// The page's live part, with the official Socket.IO client: pick a seed and watch its race with everyone else
/// watching it, and a leaderboard that updates itself. Names are put in with textContent: text, never HTML.
const live_view =
    \\<h2>Watch a race</h2>
    \\<form id=pick>Seed <input id=seed value=7 size=8> <button>Watch</button> <span id=status></span></form>
    \\<div id=live style="font:14px monospace"></div>
    \\<script src="https://cdn.socket.io/4.8.1/socket.io.min.js"
    \\  integrity="sha384-mkQ3/7FUtcGyoppY6bz/PORYoGqOl7/aSUMn2ymDOJcapfS6PHqxhRTMh1RR0Q6+" crossorigin="anonymous"></script>
    \\<script>
    \\const socket = io({ transports: ["websocket"] });
    \\const $ = (id) => document.getElementById(id);
    \\let seed = null;
    \\$("pick").onsubmit = async (event) => {
    \\  event.preventDefault();
    \\  if (seed !== null) socket.emit("unwatch", seed);
    \\  seed = Number($("seed").value);
    \\  const reply = await socket.emitWithAck("watch", seed);
    \\  $("status").textContent = `watching ${reply.room}`;
    \\};
    \\socket.on("tick", (race) => {
    \\  $("live").replaceChildren(...race.riders.map((r) => {
    \\    const row = document.createElement("div");
    \\    row.textContent = r.name + " ";
    \\    const bar = row.appendChild(document.createElement("span"));
    \\    bar.style.cssText = `display:inline-block;background:#2f6fe0;height:10px;width:${r.m / 125}%`;
    \\    return row;
    \\  }));
    \\});
    \\socket.on("finish", (f) => { $("status").textContent = `${f.winner} wins in ${Math.floor(f.clock / 60)}:${String(f.clock % 60).padStart(2, "0")}`; });
    \\const show = (board) => {
    \\  const lines = board.wins.map((w) => `${w.rider}: ${w.wins}`);
    \\  for (const c of board.courses) lines.push(`${c.course}: ` + c.fastest.map((t) => `${t.rider} ${t.time_s}s`).join(", "));
    \\  $("board").replaceChildren(...lines.map((text) => Object.assign(document.createElement("p"), { textContent: text })));
    \\};
    \\socket.on("connect", async () => show(await socket.emitWithAck("follow")));
    \\socket.on("leaderboard", show);
    \\</script>
    \\
;
// #endregion page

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

test "text from players is escaped in HTML" {
    var buf: [128]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeEscaped(&w, "<script>alert('Heap & co')</script>");
    try std.testing.expectEqualStrings("&lt;script&gt;alert(&#39;Heap &amp; co&#39;)&lt;/script&gt;", w.buffered());
}
