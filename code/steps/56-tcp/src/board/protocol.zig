//! The board's protocol: one command per line, a reply of one or more lines. Text, so you can talk to it by hand.
//!
//!     help            the commands
//!     top <course>    the five fastest wins on a course
//!     wins            wins per rider
//!     quit            close the connection

const std = @import("std");
const results = @import("sim").results;
const printTime = @import("sim").race.printTime;

// #region handle
/// What the connection does after a line: wait for the next, or close.
pub const Next = enum { more, quit };

/// Answers one line from a client, writing the reply to `out`. A reply of several lines ends with a line holding only
/// "." (the client reads until it sees one): that's how a client knows the reply is over.
pub fn handleLine(gpa: std.mem.Allocator, db: results.Db, line: []const u8, out: *std.Io.Writer) !Next {
    var arena_state: std.heap.ArenaAllocator = .init(gpa); // everything one reply needs, freed at once
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var words = std.mem.tokenizeScalar(u8, line, ' ');
    const command = words.next() orelse return .more; // an empty line: nothing to say
    if (std.mem.eql(u8, command, "top")) {
        for (try results.fastest(db, arena, words.rest(), 5), 1..) |row, place| {
            try out.print("{d}. ", .{place});
            try printTime(out, row.time_s);
            try out.print(" {s}\n", .{row.rider});
        }
        try out.writeAll(".\n");
    } else if (std.mem.eql(u8, command, "wins")) {
        for (try results.winsPerRider(db, arena)) |row| try out.print("{s} {d}\n", .{ row.rider, row.wins });
        try out.writeAll(".\n");
    } else if (std.mem.eql(u8, command, "help")) {
        try out.writeAll("help\ntop <course>\nwins\nquit\n.\n");
    } else if (std.mem.eql(u8, command, "quit")) {
        try out.writeAll("bye\n");
        return .quit;
    } else {
        try out.print("error: unknown command \"{s}\"; try help\n", .{command});
    }
    return .more;
}
// #endregion handle

// #region tests
fn sampleDb() !results.Db {
    const db = try results.open(":memory:");
    try results.add(db, .{ .race = 1, .course = "Compile Pass", .rider = "Heap", .time_s = 1270 });
    try results.add(db, .{ .race = 2, .course = "Compile Pass", .rider = "Flush", .time_s = 1250 });
    try results.add(db, .{ .race = 3, .course = "Linker Loop", .rider = "Heap", .time_s = 1300 });
    return db;
}

fn reply(db: results.Db, line: []const u8) !struct { []const u8, Next } {
    const S = struct {
        var buf: [512]u8 = undefined;
    };
    var w: std.Io.Writer = .fixed(&S.buf);
    const next = try handleLine(std.testing.allocator, db, line, &w);
    return .{ w.buffered(), next };
}

test "top: a course's fastest wins, fastest first" {
    var db = try sampleDb();
    defer results.close(&db);
    const text, const next = try reply(db, "top Compile Pass");
    try std.testing.expectEqualStrings("1. 20:50 Flush\n2. 21:10 Heap\n.\n", text);
    try std.testing.expectEqual(Next.more, next);
}

test "wins, an unknown command, an empty line, and quit" {
    var db = try sampleDb();
    defer results.close(&db);
    try std.testing.expectEqualStrings("Heap 2\nFlush 1\n.\n", (try reply(db, "wins"))[0]);
    try std.testing.expectEqualStrings("error: unknown command \"jump\"; try help\n", (try reply(db, "jump"))[0]);
    try std.testing.expectEqualStrings("", (try reply(db, ""))[0]);
    const text, const next = try reply(db, "quit");
    try std.testing.expectEqualStrings("bye\n", text);
    try std.testing.expectEqual(Next.quit, next);
}

test "a course nobody has raced has an empty board, not an error" {
    var db = try sampleDb();
    defer results.close(&db);
    try std.testing.expectEqualStrings(".\n", (try reply(db, "top Heap Hill"))[0]);
}
// #endregion tests
