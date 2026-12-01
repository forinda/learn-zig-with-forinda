//! Commits: a snapshot (a tree), who made it and when, a message, and the commit or commits before it. Each commit
//! names its parent by id, and an id covers everything it names: change any old commit and every id after it
//! changes. History can't be rewritten quietly.

const std = @import("std");
const object = @import("object.zig");
const pack = @import("pack.zig");
const Io = std.Io;
const Allocator = std.mem.Allocator;

// #region commit
/// Who did something, and when: "Ada <ada@example.com> 1764547200 +0000" (seconds since 1970, and the time zone).
pub const Ident = struct { name: []const u8, email: []const u8, time: i64, zone: []const u8 = "+0000" };

pub const Commit = struct {
    tree: object.Id,
    parent: ?object.Id = null, // none for the first commit (a merge would have two: zit doesn't merge)
    author: Ident,
    committer: Ident,
    message: []const u8,
};
// #endregion commit

// #region encode
/// The commit's bytes, header lines then a blank line then the message, exactly as git writes them.
pub fn encode(w: *Io.Writer, c: Commit) !void {
    try w.print("tree {s}\n", .{&object.hex(c.tree)});
    if (c.parent) |p| try w.print("parent {s}\n", .{&object.hex(p)});
    try w.print("author {s} <{s}> {d} {s}\n", .{ c.author.name, c.author.email, c.author.time, c.author.zone });
    try w.print("committer {s} <{s}> {d} {s}\n", .{ c.committer.name, c.committer.email, c.committer.time, c.committer.zone });
    try w.print("\n{s}\n", .{std.mem.trimEnd(u8, c.message, "\n")}); // one newline at the end, as git keeps it
}
// #endregion encode

/// A commit's bytes back into its parts (the strings point into `content`).
pub fn decode(content: []const u8) !Commit {
    const blank = std.mem.indexOf(u8, content, "\n\n") orelse return error.Corrupt;
    var c: Commit = .{ .tree = undefined, .author = undefined, .committer = undefined, .message = content[blank + 2 ..] };
    var lines = std.mem.splitScalar(u8, content[0..blank], '\n');
    var have_tree = false;
    while (lines.next()) |line| {
        const space = std.mem.indexOfScalar(u8, line, ' ') orelse return error.Corrupt;
        const value = line[space + 1 ..];
        const key = line[0..space];
        if (std.mem.eql(u8, key, "tree")) {
            c.tree = try object.parseHex(value);
            have_tree = true;
        } else if (std.mem.eql(u8, key, "parent")) {
            if (c.parent == null) c.parent = try object.parseHex(value); // the first parent: the line zit follows
        } else if (std.mem.eql(u8, key, "author")) {
            c.author = try parseIdent(value);
        } else if (std.mem.eql(u8, key, "committer")) {
            c.committer = try parseIdent(value);
        } // other headers (gpgsig, encoding): kept in the bytes, not needed here
    }
    if (!have_tree) return error.Corrupt;
    return c;
}

fn parseIdent(text: []const u8) !Ident {
    const lt = std.mem.indexOfScalar(u8, text, '<') orelse return error.Corrupt;
    const gt = std.mem.indexOfScalarPos(u8, text, lt, '>') orelse return error.Corrupt;
    var rest = std.mem.tokenizeScalar(u8, text[gt + 1 ..], ' ');
    const time = std.fmt.parseInt(i64, rest.next() orelse return error.Corrupt, 10) catch return error.Corrupt;
    return .{ .name = std.mem.trimEnd(u8, text[0..lt], " "), .email = text[lt + 1 .. gt], .time = time, .zone = rest.next() orelse "+0000" };
}

// #region date
/// A time as `git log` shows it: "Mon Dec 1 00:00:00 2025 +0000", the clock as it read where the commit was made:
/// the time plus its zone's offset (+0300 is three hours ahead of UTC).
pub fn writeDate(w: *Io.Writer, time: i64, zone: []const u8) !void {
    const seconds: std.time.epoch.EpochSeconds = .{ .secs = @intCast(time + offsetSeconds(zone)) };
    const day = seconds.getEpochDay();
    const year_day = day.calculateYearDay();
    const month_day = year_day.calculateMonthDay();
    const clock = seconds.getDaySeconds();
    const weekdays = [_][]const u8{ "Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed" }; // 1 January 1970 was a Thursday
    const months = [_][]const u8{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };
    try w.print("{s} {s} {d} {d:0>2}:{d:0>2}:{d:0>2} {d} {s}", .{
        weekdays[day.day % 7],      months[@backingInt(month_day.month) - 1],
        month_day.day_index + 1,    clock.getHoursIntoDay(),
        clock.getMinutesIntoHour(), clock.getSecondsIntoMinute(),
        year_day.year,              zone,
    });
}
// #endregion date

/// "+0300" as seconds: +10800. Anything unreadable counts as UTC.
fn offsetSeconds(zone: []const u8) i64 {
    if (zone.len != 5 or (zone[0] != '+' and zone[0] != '-')) return 0;
    const hours = std.fmt.parseInt(i64, zone[1..3], 10) catch return 0;
    const minutes = std.fmt.parseInt(i64, zone[3..5], 10) catch return 0;
    const s = hours * 3600 + minutes * 60;
    return if (zone[0] == '-') -s else s;
}

test "a date in the commit's own zone, as git log shows it" {
    var out: Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeDate(&out.writer, 1764613597, "+0300"); // 18:26:37 UTC
    try std.testing.expectEqualStrings("Mon Dec 1 21:26:37 2025 +0300", out.written());
    out.clearRetainingCapacity();
    try writeDate(&out.writer, 1764613597, "-0530");
    try std.testing.expectEqualStrings("Mon Dec 1 12:56:37 2025 -0530", out.written());
}

// #region log
/// The history from `start`, newest first, as `git log` prints it, following each commit's first parent.
pub fn log(io: Io, gpa: Allocator, git_dir: Io.Dir, w: *Io.Writer, start: object.Id) !void {
    var next: ?object.Id = start;
    var first = true;
    while (next) |id| {
        const o = try pack.readAny(io, gpa, git_dir, id);
        defer gpa.free(o.content);
        if (o.kind != .commit) return error.NotACommit;
        const c = try decode(o.content);
        if (!first) try w.writeAll("\n");
        first = false;
        try w.print("commit {s}\nAuthor: {s} <{s}>\nDate:   ", .{ &object.hex(id), c.author.name, c.author.email });
        try writeDate(w, c.author.time, c.author.zone);
        try w.writeAll("\n\n");
        var lines = std.mem.splitScalar(u8, std.mem.trimEnd(u8, c.message, "\n"), '\n');
        while (lines.next()) |line| try w.print("    {s}\n", .{line});
        next = c.parent;
    }
}
// #endregion log

const ada: Ident = .{ .name = "Ada", .email = "ada@example.com", .time = 1764547200 };

// #region test-git
test "the same commit gets git's id (from `git commit-tree` with the same author, time and message)" {
    const gpa = std.testing.allocator;
    const tree = try object.parseHex("8c8621ac311743191cada6b7c5d89844a4176084");
    var bytes: Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try encode(&bytes.writer, .{ .tree = tree, .author = ada, .committer = ada, .message = "First commit" });
    const first = object.hash(.commit, bytes.written());
    try std.testing.expectEqualStrings("17b7b59a69624b79890672d7a23be86762ab3e3c", &object.hex(first));
    bytes.clearRetainingCapacity();
    try encode(&bytes.writer, .{ .tree = tree, .parent = first, .author = ada, .committer = ada, .message = "Second" });
    try std.testing.expectEqualStrings("ab84b0e78d2af6f2ef9a4ba5ad6ad1fc2213c6e3", &object.hex(object.hash(.commit, bytes.written())));
}
// #endregion test-git

test "git log's output, byte for byte, for those two commits" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const tree = try object.parseHex("8c8621ac311743191cada6b7c5d89844a4176084");
    var bytes: Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try encode(&bytes.writer, .{ .tree = tree, .author = ada, .committer = ada, .message = "First commit" });
    const first = try object.write(io, gpa, tmp.dir, .commit, bytes.written());
    bytes.clearRetainingCapacity();
    try encode(&bytes.writer, .{ .tree = tree, .parent = first, .author = ada, .committer = ada, .message = "Second" });
    const second = try object.write(io, gpa, tmp.dir, .commit, bytes.written());
    var out: Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try log(io, gpa, tmp.dir, &out.writer, second);
    try std.testing.expectEqualStrings(
        \\commit ab84b0e78d2af6f2ef9a4ba5ad6ad1fc2213c6e3
        \\Author: Ada <ada@example.com>
        \\Date:   Mon Dec 1 00:00:00 2025 +0000
        \\
        \\    Second
        \\
        \\commit 17b7b59a69624b79890672d7a23be86762ab3e3c
        \\Author: Ada <ada@example.com>
        \\Date:   Mon Dec 1 00:00:00 2025 +0000
        \\
        \\    First commit
        \\
    , out.written());
}
