//! net: a resolver, run against a packet kept in the program rather than a server.
//!
//!     net
//!
//! Nothing here opens a socket. A reply captured from a real server is in `fixtures.zig`, and this reads it the
//! way the resolver would read one off the wire, so the output is the same on every machine.

const std = @import("std");
const dns = @import("dns.zig");
const fixtures = @import("fixtures.zig");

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
}

/// The ttl of the first answer, for the line that says why the cache let it go.
fn found_ttl(message: dns.Message) u32 {
    return if (message.answers.len > 0) message.answers[0].ttl else 0;
}

// Without this the test target has no reason to analyse these files, so `zig build test` compiles
// and runs nothing while reporting success.
test {
    _ = dns;
}
