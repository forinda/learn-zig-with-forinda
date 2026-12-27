//! The model behind an HTTP server, sending each word as it is written.
//!
//! Two things make this more than "call the model in a handler".
//!
//! The first is **streaming**. A story of sixty words takes about as long as sixty words take; a reply that waits
//! for all of them shows nothing for that whole time. Sent one at a time, the first word arrives after one word's
//! work. The total is the same and the waiting is not, which is why every assistant you have used streams.
//!
//! The second is **sharing**. The weights are read and never written, so every request can use the same ones. What
//! a request cannot share is its cache and its scratch arena, because those hold where *it* has got to. One model
//! in memory, one cache per request.
//!
//! Server-sent events carry the words: a long-lived response of `data: ...` lines, which is what a browser's
//! `EventSource` reads and what real assistant APIs send.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Gpt = @import("gpt.zig").Gpt;
const cache = @import("cache.zig");
const choose = @import("choose.zig");
const run = @import("run.zig");
const streams = @import("stream.zig");
const tokens = @import("tokens.zig");

const net = std.Io.net;

/// What every request shares: the weights, and the tokenizer. Read, never written.
pub const Shared = struct {
    net: *const Gpt,
    tokenizer: tokens.Tokenizer,
    step: usize,
    /// Where a story's seed comes from when the request does not give one. A counter rather than a clock, so the
    /// server's stories are different from each other and the whole run is still repeatable from its first seed.
    seeds: *std.atomic.Value(u64),
};

/// What one request asked for.
pub const Asked = struct {
    start: []const u8 = "Once upon a time",
    words: usize = 60,
    how: choose.How = .{ .top = 40 },
    /// Null when the request did not ask for one. `seed=0` is a seed like any other, so it cannot be the way
    /// "no seed" is written: someone who sends it twice should get the same story twice.
    seed: ?u64 = null,

    /// Reads `/write?start=Once+upon&words=40&heat=0.8`.
    ///
    /// Everything is clamped rather than refused: a request asking for 10,000 words is a request from someone who
    /// did not read the limits, not an attack, and a story of `run.length` is a fine answer to it.
    pub fn parse(arena: Allocator, target: []const u8) !Asked {
        var asked: Asked = .{};
        const q = std.mem.indexOfScalar(u8, target, '?') orelse return asked;
        var pairs = std.mem.splitScalar(u8, target[q + 1 ..], '&');
        while (pairs.next()) |pair| {
            const eq = std.mem.indexOfScalar(u8, pair, '=') orelse continue;
            const key = pair[0..eq];
            const raw = pair[eq + 1 ..];
            if (std.mem.eql(u8, key, "start")) {
                asked.start = try unescape(arena, raw);
            } else if (std.mem.eql(u8, key, "words")) {
                asked.words = std.math.clamp(std.fmt.parseInt(usize, raw, 10) catch 60, 1, run.length - 1);
            } else if (std.mem.eql(u8, key, "heat")) {
                const heat = std.fmt.parseFloat(f64, raw) catch 0;
                if (heat > 0) asked.how = .{ .heat = std.math.clamp(heat, 0.1, 2.0) };
            } else if (std.mem.eql(u8, key, "seed")) {
                asked.seed = std.fmt.parseInt(u64, raw, 10) catch null;
            }
        }
        return asked;
    }
};

/// `Once+upon+a+time` and `%2C` back into text.
pub fn unescape(arena: Allocator, raw: []const u8) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var at: usize = 0;
    while (at < raw.len) : (at += 1) {
        switch (raw[at]) {
            '+' => try out.append(arena, ' '),
            '%' => {
                // A '%' that is not followed by two hex digits is just a '%': "100%" means a hundred per cent, and
                // dropping it would quietly change what someone typed.
                if (at + 2 >= raw.len) {
                    try out.append(arena, '%');
                    continue;
                }
                const byte = std.fmt.parseInt(u8, raw[at + 1 .. at + 3], 16) catch {
                    try out.append(arena, '%');
                    continue;
                };
                try out.append(arena, byte);
                at += 2;
            },
            else => try out.append(arena, raw[at]),
        }
    }
    return out.items;
}

/// One `data:` line. A word can hold a newline, which would end the event early, so each line of it is sent as its
/// own `data:` — which is exactly what the event stream format says to do. A reader joins consecutive `data:`
/// fields back together with a newline between them, so the lines go out as they are: an extra empty field here
/// would put a second newline in the story.
pub fn event(w: *std.Io.Writer, word: []const u8) !void {
    var lines = std.mem.splitScalar(u8, word, '\n');
    while (lines.next()) |line| try w.print("data: {s}\n", .{line});
    try w.writeAll("\n");
}

/// Serves one connection: a page, or a story.
pub fn handle(io: std.Io, gpa: Allocator, shared: *const Shared, stream: net.Stream, idle: std.Io.Duration) void {
    defer stream.close(io);
    var read_buf: [4096]u8 = undefined;
    var write_buf: [4096]u8 = undefined;
    var reader = stream.reader(io, &read_buf);
    var writer = stream.writer(io, &write_buf);
    var http: std.http.Server = .init(&reader.interface, &writer.interface);

    var request = receive(io, &http, idle) catch return;
    reply(gpa, shared, &request) catch {};
    writer.interface.flush() catch {};
}

fn receive(io: std.Io, http: *std.http.Server, idle: std.Io.Duration) !std.http.Server.Request {
    // A connection that opens and says nothing holds a slot for ever; this gives it a deadline instead.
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

fn reply(gpa: Allocator, shared: *const Shared, request: *std.http.Server.Request) !void {
    const target = request.head.target;
    if (std.mem.startsWith(u8, target, "/write")) return write(gpa, shared, request, target);
    if (std.mem.eql(u8, target, "/") or std.mem.startsWith(u8, target, "/?"))
        return request.respond(page, .{ .extra_headers = &.{.{ .name = "content-type", .value = "text/html; charset=utf-8" }} });
    return request.respond("not here\n", .{ .status = .not_found });
}

/// The story, as server-sent events: one word per event, then `done`.
fn write(gpa: Allocator, shared: *const Shared, request: *std.http.Server.Request, target: []const u8) !void {
    // Everything this request allocates, freed together when it ends. The weights are not in here.
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const allocator = arena.allocator();

    const asked = try Asked.parse(allocator, target);
    const start = shared.tokenizer.encode(allocator, asked.start) catch &.{};
    if (start.len == 0 or start.len >= run.length) return request.respond("nothing to write from\n", .{ .status = .bad_request });

    var send_buf: [1024]u8 = undefined;
    var body = try request.respondStreaming(&send_buf, .{ .respond_options = .{ .extra_headers = &.{
        .{ .name = "content-type", .value = "text/event-stream" },
        .{ .name = "cache-control", .value = "no-cache" },
    } } });
    const w = &body.writer;

    // This request's own place in the story: a cache and a scratch arena nobody else touches.
    var scratch: std.heap.ArenaAllocator = .init(gpa);
    defer scratch.deinit();
    var kept: cache.Cache = try .init(
        allocator,
        run.options.depth * run.options.heads,
        run.length,
        run.options.size / run.options.heads,
    );
    // A seed in the query makes a story repeatable, which is what the tests and the page's examples want; without
    // one, two people asking the same thing should not get the same story.
    const seed = asked.seed orelse shared.seeds.fetchAdd(1, .monotonic);
    var rolls: std.Random.DefaultPrng = .init(seed);
    var stream = try streams.Stream.init(allocator, &scratch, shared.net, &kept, rolls.random(), asked.how, start);

    // One piece's text. A piece is a few characters; this is generous, and a piece too long for it is skipped
    // rather than allowed to cut the stream short.
    var word_buf: [256]u8 = undefined;
    for (0..asked.words) |_| {
        const piece = (try stream.word()) orelse break;
        var into: std.Io.Writer = .fixed(&word_buf);
        shared.tokenizer.decode(&into, &.{piece}) catch continue;
        try event(w, into.buffered());
        // Two buffers sit between a word and the socket, and both have to be emptied or the words arrive together
        // at the end — which is exactly the thing this step is about. `w.flush()` pushes the word through the
        // chunked framing into the connection's writer; `body.flush()` pushes that out to the socket. Flushing
        // only the second leaves the word sitting in the first, and the stream looks like it is not streaming.
        try w.flush();
        try body.flush();
    }
    try w.writeAll("event: done\ndata: \n\n");
    try body.end();
}

/// A page to try it from: a box, a button, and an EventSource that writes words as they come.
const page =
    \\<!doctype html><meta charset="utf-8"><title>A model, over HTTP</title>
    \\<meta name="viewport" content="width=device-width,initial-scale=1">
    \\<style>
    \\ body{font:16px/1.6 system-ui,sans-serif;max-width:42rem;margin:3rem auto;padding:0 1rem;color:#172137}
    \\ h1{font-size:1.3rem} input,button{font:inherit;padding:.5rem}
    \\ input{width:60%;border:1px solid #c9d4e8;border-radius:6px}
    \\ button{background:#2f6fe0;color:#fff;border:0;border-radius:6px;cursor:pointer}
    \\ #out{margin-top:1.5rem;white-space:pre-wrap;min-height:6rem;border-left:3px solid #ff6a2b;padding-left:1rem}
    \\ #how{color:#5a6b86;font-size:.9rem}
    \\ @media(prefers-color-scheme:dark){body{background:#0c1221;color:#e7edf0}}
    \\</style>
    \\<h1>A model, over HTTP</h1>
    \\<form id="f"><input id="q" value="Once upon a time" aria-label="How the story starts">
    \\<button>Write</button></form>
    \\<p id="how"></p><div id="out"></div>
    \\<script>
    \\const out=document.getElementById('out'),how=document.getElementById('how')
    \\let es
    \\document.getElementById('f').onsubmit=e=>{
    \\  e.preventDefault(); if(es)es.close()
    \\  out.textContent=''; how.textContent='waiting…'
    \\  const began=performance.now(); let first=null, words=0
    \\  es=new EventSource('/write?words=60&start='+encodeURIComponent(document.getElementById('q').value))
    \\  es.onmessage=m=>{
    \\    if(first===null)first=performance.now()-began
    \\    words++; out.textContent+=m.data
    \\    how.textContent=`first word ${first.toFixed(0)} ms · ${words} words · ${(performance.now()-began).toFixed(0)} ms`
    \\  }
    \\  es.addEventListener('done',()=>es.close())
    \\  es.onerror=()=>{es.close(); how.textContent+=' (stopped)'}
    \\}
    \\</script>
;

test "a query says what to write" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const asked = try Asked.parse(arena.allocator(), "/write?start=Once+upon+a+time&words=12&seed=7");
    try std.testing.expectEqualStrings("Once upon a time", asked.start);
    try std.testing.expectEqual(@as(usize, 12), asked.words);
    try std.testing.expectEqual(@as(?u64, 7), asked.seed);
}

test "an empty query still writes something" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const asked = try Asked.parse(arena.allocator(), "/write");
    try std.testing.expectEqualStrings("Once upon a time", asked.start);
    try std.testing.expectEqual(@as(usize, 60), asked.words);
}

test "seed zero is a seed, not the absence of one" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const zero = try Asked.parse(arena.allocator(), "/write?seed=0");
    const none = try Asked.parse(arena.allocator(), "/write");
    try std.testing.expectEqual(@as(?u64, 0), zero.seed);
    try std.testing.expectEqual(@as(?u64, null), none.seed);
}

test "a request for more words than the model holds is cut down, not refused" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const asked = try Asked.parse(arena.allocator(), "/write?words=100000");
    try std.testing.expectEqual(run.length - 1, asked.words);
    const none = try Asked.parse(arena.allocator(), "/write?words=0");
    try std.testing.expectEqual(@as(usize, 1), none.words);
}

test "escapes come back as the text they stand for" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("a b", try unescape(a, "a+b"));
    try std.testing.expectEqualStrings("a,b", try unescape(a, "a%2Cb"));
    try std.testing.expectEqualStrings("100%", try unescape(a, "100%"));
    try std.testing.expectEqualStrings("héllo", try unescape(a, "h%C3%A9llo"));
}

test "a word with a newline stays one event" {
    var buf: [64]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try event(&w, "a\nb");
    // Two data lines, which a reader joins with one newline between them, giving back "a\nb"; one blank line, so
    // it is one event and not two.
    try std.testing.expectEqualStrings("data: a\ndata: b\n\n", w.buffered());
}

test "an ordinary word is one data line" {
    var buf: [64]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try event(&w, " cat");
    try std.testing.expectEqualStrings("data:  cat\n\n", w.buffered());
}
