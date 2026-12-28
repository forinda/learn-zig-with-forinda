//! net: a resolver, a handshake, the link beneath them, and streams that no longer wait on each other.
//!
//!     net
//!
//! Nothing here opens a socket. A reply captured from a real server is in `fixtures.zig`, and this reads it the
//! way the resolver would read one off the wire, so the output is the same on every machine.

const std = @import("std");
const dns = @import("dns.zig");
const fixtures = @import("fixtures.zig");
const tls = @import("tls.zig");
const link = @import("link.zig");
const congestion = @import("congestion.zig");
const h2 = @import("h2.zig");
const hpack = @import("hpack.zig");
const quic = @import("quic.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const gpa = init.arena.allocator();

    // #region question
    const question: dns.Question = .{ .name = "www.example.com", .kind = .a };
    const asked = try dns.build(gpa, question, 0x1234);
    try out.print("asking for {s}, {t}: {d} bytes\n", .{ question.name, question.kind, asked.len });
    try out.writeAll("  the name on the wire:");
    for (asked[12..29]) |byte| {
        if (byte < 32) try out.print(" [{d}]", .{byte}) else try out.print("{c}", .{byte});
    }
    try out.writeAll("\n\n");
    // #endregion question

    // #region answers
    const message = try dns.parse(gpa, &fixtures.a_response);
    try out.print("the reply holds {d} answer(s), truncated: {}\n", .{ message.answers.len, message.truncated });
    for (message.answers) |answer| {
        try out.print("  {s} is {d}.{d}.{d}.{d}, good for {d} seconds\n", .{
            answer.name,  answer.data.a[0], answer.data.a[1], answer.data.a[2],
            answer.data.a[3], answer.ttl,
        });
    }
    // #endregion answers

    // #region cache
    var cache: dns.Cache = .init(gpa);
    for (message.answers) |answer| try cache.put(answer, 0);
    try out.writeAll("\nand once it is kept, asking again costs nothing:\n");
    for ([_]i64{ 0, 3599, 3601 }) |now| {
        if (cache.get(question.name, question.kind, now)) |found| {
            try out.print("  at {d} seconds: {d}.{d}.{d}.{d}\n", .{
                now, found.data.a[0], found.data.a[1], found.data.a[2], found.data.a[3],
            });
        } else {
            try out.print("  at {d} seconds: gone, its {d} seconds are up — ask the server again\n", .{ now, found_ttl(message) });
        }
    }
    // #endregion cache

    // #region handshake
    // Two key pairs, fixed rather than random so the output is the same every run. A real handshake generates
    // these per connection, and reusing one would hand every past conversation to anyone who later learns it.
    const client = std.crypto.dh.X25519.KeyPair.generateDeterministic(@splat(1));
    const server = std.crypto.dh.X25519.KeyPair.generateDeterministic(@splat(2));
    const shared = try std.crypto.dh.X25519.scalarmult(client.secret_key, server.public_key);
    try out.writeAll("\nthe handshake, with both sides' keys fixed so this prints the same every time:\n");
    try out.print("  shared secret:  {x}\n", .{shared[0..8]});

    var transcript: [32]u8 = undefined;
    std.crypto.hash.sha2.Sha256.hash("client hello | server hello", &transcript, .{});
    const keys = tls.schedule(shared, transcript);
    try out.print("  client key:     {x}\n", .{keys.client_key});
    try out.print("  server key:     {x}\n", .{keys.server_key});
    try out.writeAll("  the two directions never share a key, so a record cannot be played back the way it came\n");
    // #endregion handshake

    // #region record
    const request = "GET / HTTP/1.1";
    const sealed = try tls.seal(gpa, keys, .client, 0, request);
    try out.print("\n{d} bytes of request become a {d}-byte record:\n", .{ request.len, sealed.len });
    try out.print("  on the wire:    {x}\n", .{sealed[0..@min(sealed.len, 16)]});
    const opened = try tls.open(gpa, keys, .client, 0, sealed);
    try out.print("  opened again:   {s}\n", .{opened});
    // The number is never sent: both ends count. A record replayed at the wrong count fails its tag.
    if (tls.open(gpa, keys, .client, 1, sealed)) |_| {
        try out.writeAll("  replayed:       opened, which would be a hole\n");
    } else |err| {
        try out.print("  replayed at the next sequence: {t}\n", .{err});
    }
    // #endregion record

    // #region table
    // Two hundred packets over a simulated link, at five loss rates. The loss is seeded and the clock is the
    // simulation's own, so these numbers are the same on every machine - which is what makes them quotable.
    try out.writeAll("\n200 packets over a link with 10 ms each way, by how much it loses:\n\n");
    try out.writeAll("  loss   delivered   sent twice   simulated ms\n");
    for ([_]f64{ 0, 0.01, 0.05, 0.1, 0.2 }) |loss| {
        var l: link.Link = .init(.{ .loss = loss, .delay_ms = 10, .seed = 7 });
        const stats = congestion.run(&l, 200);
        try out.print("  {d:>4.0}%   {d:>9}   {d:>10}   {d:>12}\n", .{
            loss * 100, stats.delivered, stats.retransmits, stats.ms,
        });
    }
    try out.writeAll("\neverything arrives at every rate: that is what the retransmissions buy.\n");
    // #endregion table

    // #region frames
    var framed: std.Io.Writer.Allocating = .init(gpa);
    try h2.writeFrame(&framed.writer, .{ .kind = .headers, .flags = 0x04, .stream = 1, .payload = "GET /" });
    try h2.writeFrame(&framed.writer, .{ .kind = .headers, .flags = 0x04, .stream = 3, .payload = "GET /style.css" });
    try h2.writeFrame(&framed.writer, .{ .kind = .data, .flags = 0, .stream = 1, .payload = "<html>" });
    try out.print("\ntwo requests and a reply, interleaved on one connection: {d} bytes\n", .{framed.written().len});
    var at: usize = 0;
    while (at < framed.written().len) {
        const frame = try h2.readFrame(framed.written()[at..]);
        try out.print("  stream {d:>2}  {t:<8} {d:>3} bytes  {s}\n", .{
            frame.stream, frame.kind, frame.payload.len, frame.payload,
        });
        at += h2.header_len + frame.payload.len;
    }
    // #endregion frames

    // #region hpack
    var table: hpack.Table = .init(gpa);
    const method = try table.get(2);
    const scheme = try table.get(7);
    const spelled = method.name.len + method.value.len + scheme.name.len + scheme.value.len;
    try out.print("\nindex 2 is {s} {s} and index 7 is {s} {s}: 2 bytes where the text is {d}\n", .{
        method.name, method.value, scheme.name, scheme.value, spelled,
    });
    try table.insert(.{ .name = "x-trace", .value = "abc123" });
    const traced = try table.get(62);
    try out.print("  a header this connection added is index 62: {s} {s}\n", .{ traced.name, traced.value });
    // #endregion hpack

    // #region headofline
    // The cost HTTP/2 could not remove, because it is the connection's doing and not the protocol's.
    const cost = h2.headOfLine(.{ .frames = 8, .lost = 3 });
    try out.print("\neight frames down one connection, two streams, one frame lost:\n", .{});
    try out.print("  {d} frames arrived and waited, across {d} streams\n", .{ cost.delayed_frames, cost.delayed_streams });
    try out.writeAll("  the other stream lost nothing and still waited: that is head-of-line blocking\n");
    // #endregion headofline

    // #region varint
    try out.writeAll("\nQUIC's integers are as long as they need to be:\n");
    for ([_]u64{ 37, 15_293, 494_878_333, 151_288_809_941_952_652 }) |value| {
        var enc: std.Io.Writer.Allocating = .init(gpa);
        defer enc.deinit();
        try quic.writeVarint(&enc.writer, value);
        try out.print("  {d:>19}  {d} byte(s)  {x}\n", .{ value, enc.written().len, enc.written() });
    }
    // #endregion varint

    // #region reassembly
    // The second half of a stream arrives before the first. Handing it over now would give the reader bytes 8
    // to 15 as though they were the start, so it is held until the gap in front of it is filled.
    var one: quic.Stream = .init(gpa, 0);
    defer one.deinit();
    try one.receive(.{ .stream = 0, .offset = 8, .fin = false, .data = "89abcdef" });
    try out.print("\nbytes 8 to 15 arrive first; readable so far: \"{s}\"\n", .{one.readable()});
    try one.receive(.{ .stream = 0, .offset = 0, .fin = false, .data = "01234567" });
    try out.print("then 0 to 7 arrives and both come at once: \"{s}\"\n", .{one.readable()});
    // #endregion reassembly

    // #region comparison
    // The same eight frames and the same lost frame as the step before, over per-stream reassembly.
    var connection: quic.Connection = .init(gpa);
    defer connection.deinit();
    const quic_cost = try connection.deliver(.{ .frames = 8, .lost = 3 });
    try out.writeAll("\nthe same eight frames, the same loss, counted the same way:\n");
    try out.print("  over one ordered connection:  {d} frames waiting, across {d} streams\n", .{
        cost.delayed_frames, cost.delayed_streams,
    });
    try out.print("  over per-stream reassembly:   {d} frames waiting, across {d} stream\n", .{
        quic_cost.delayed_frames, quic_cost.delayed_streams,
    });
    try out.writeAll("  the stream that lost nothing now waits for nothing\n");
    // #endregion comparison
}

/// The ttl of the first answer, for the line that says why the cache let it go.
fn found_ttl(message: dns.Message) u32 {
    return if (message.answers.len > 0) message.answers[0].ttl else 0;
}

// Without this the test target has no reason to analyse these files, so `zig build test` compiles
// and runs nothing while reporting success.
test {
    _ = dns;
    _ = tls;
    _ = link;
    _ = congestion;
    _ = h2;
    _ = hpack;
    _ = quic;
}
