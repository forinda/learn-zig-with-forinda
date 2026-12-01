//! The commands zedis knows: a table from name to function, and the rules every command shares.

const std = @import("std");
const resp = @import("resp.zig");
const Store = @import("store.zig").Store;
const Writer = std.Io.Writer;
const Args = []const []const u8;

// #region table
const Command = struct {
    name: []const u8,
    /// As Redis counts it, the name included: 2 means exactly two (`GET key`), -2 at least two (`DEL key ...`).
    arity: i32,
    run: *const fn (store: *Store, reply: *Writer, args: Args) anyerror!void,
};

const table = [_]Command{
    .{ .name = "ping", .arity = -1, .run = ping },
    .{ .name = "echo", .arity = 2, .run = echo },
    .{ .name = "set", .arity = -3, .run = set },
    .{ .name = "get", .arity = 2, .run = get },
    .{ .name = "del", .arity = -2, .run = del },
    .{ .name = "exists", .arity = -2, .run = exists },
    .{ .name = "incr", .arity = 2, .run = incr },
    .{ .name = "decr", .arity = 2, .run = decr },
    .{ .name = "incrby", .arity = 3, .run = incrby },
    .{ .name = "decrby", .arity = 3, .run = decrby },
    .{ .name = "mget", .arity = -2, .run = mget },
    .{ .name = "keys", .arity = 2, .run = keys },
    .{ .name = "command", .arity = -1, .run = command },
};
// #endregion table

// #region run
/// Answers one command into `reply`. The store is locked for the command's whole run, and nothing in here writes
/// to the network, so the lock is never held while a slow client is being sent its reply.
pub fn run(io: std.Io, store: *Store, reply: *Writer, args: Args) !void {
    const cmd = for (table) |c| {
        if (std.ascii.eqlIgnoreCase(c.name, args[0])) break c;
    } else return unknown(reply, args);
    const n: i32 = @intCast(@min(args.len, std.math.maxInt(i32)));
    if ((cmd.arity > 0 and n != cmd.arity) or (cmd.arity < 0 and n < -cmd.arity)) {
        return reply.print("-ERR wrong number of arguments for '{s}' command\r\n", .{cmd.name});
    }
    try store.mutex.lock(io);
    defer store.mutex.unlock(io);
    try cmd.run(store, reply, args);
}
// #endregion run

fn unknown(reply: *Writer, args: Args) !void {
    try reply.print("-ERR unknown command `{s}`, with args beginning with: ", .{args[0]});
    for (args[1..]) |arg| try reply.print("`{s}`, ", .{arg});
    try reply.writeAll("\r\n");
}

fn ping(_: *Store, reply: *Writer, args: Args) !void {
    if (args.len > 2) return reply.writeAll("-ERR wrong number of arguments for 'ping' command\r\n");
    return if (args.len == 2) resp.bulk(reply, args[1]) else resp.simple(reply, "PONG");
}

fn echo(_: *Store, reply: *Writer, args: Args) !void {
    try resp.bulk(reply, args[1]);
}

fn set(store: *Store, reply: *Writer, args: Args) !void {
    if (args.len > 3) return resp.err(reply, "ERR syntax error");
    try store.set(args[1], args[2]);
    try resp.simple(reply, "OK");
}

fn get(store: *Store, reply: *Writer, args: Args) !void {
    try resp.bulk(reply, store.get(args[1]));
}

fn del(store: *Store, reply: *Writer, args: Args) !void {
    var removed: i64 = 0;
    for (args[1..]) |key| removed += @intFromBool(store.remove(key));
    try resp.int(reply, removed);
}

fn exists(store: *Store, reply: *Writer, args: Args) !void {
    var found: i64 = 0; // a key named twice counts twice, as in Redis
    for (args[1..]) |key| found += @intFromBool(store.get(key) != null);
    try resp.int(reply, found);
}

fn mget(store: *Store, reply: *Writer, args: Args) !void {
    try resp.array(reply, args.len - 1);
    for (args[1..]) |key| try resp.bulk(reply, store.get(key));
}

/// Enough for redis-cli, which asks for the list of commands when it starts: an empty list.
fn command(_: *Store, reply: *Writer, _: Args) !void {
    try resp.array(reply, 0);
}

// #region incr
fn incr(store: *Store, reply: *Writer, args: Args) !void {
    try addTo(store, reply, args[1], 1);
}
fn decr(store: *Store, reply: *Writer, args: Args) !void {
    try addTo(store, reply, args[1], -1);
}
fn incrby(store: *Store, reply: *Writer, args: Args) !void {
    const by = integer(args[2]) orelse return resp.err(reply, "ERR value is not an integer or out of range");
    try addTo(store, reply, args[1], by);
}
fn decrby(store: *Store, reply: *Writer, args: Args) !void {
    const by = integer(args[2]) orelse return resp.err(reply, "ERR value is not an integer or out of range");
    if (by == std.math.minInt(i64)) return resp.err(reply, "ERR decrement would overflow");
    try addTo(store, reply, args[1], -by);
}

/// The key's number plus `by`, stored back as text: Redis keeps numbers as strings, and counts in them.
fn addTo(store: *Store, reply: *Writer, key: []const u8, by: i64) !void {
    const now = if (store.get(key)) |v| integer(v) orelse return resp.err(reply, "ERR value is not an integer or out of range") else 0;
    const sum, const overflow = @addWithOverflow(now, by);
    if (overflow == 1) return resp.err(reply, "ERR increment or decrement would overflow");
    var text: [20]u8 = undefined;
    try store.set(key, std.fmt.bufPrint(&text, "{d}", .{sum}) catch unreachable);
    try resp.int(reply, sum);
}

/// A whole number written the one way Redis writes it: no `+`, no leading zeros, no `-0`. Null for anything else.
fn integer(text: []const u8) ?i64 {
    if (text.len == 0 or text.len > 20 or text[0] == '+') return null;
    const digits = if (text[0] == '-') text[1..] else text;
    if (digits.len == 0 or (digits[0] == '0' and (digits.len > 1 or text[0] == '-'))) return null;
    return std.fmt.parseInt(i64, text, 10) catch null;
}
// #endregion incr

// #region keys
fn keys(store: *Store, reply: *Writer, args: Args) !void {
    var found: std.ArrayList([]const u8) = .empty;
    defer found.deinit(store.gpa);
    var all = store.map.keyIterator();
    while (all.next()) |key| if (matches(args[1], key.*)) try found.append(store.gpa, key.*);
    try resp.array(reply, found.items.len);
    for (found.items) |key| try resp.bulk(reply, key);
}

/// A glob pattern, as KEYS takes it: `*` matches any run of bytes, `?` any one byte, anything else itself.
fn matches(pattern: []const u8, text: []const u8) bool {
    if (pattern.len == 0) return text.len == 0;
    return switch (pattern[0]) {
        '*' => matches(pattern[1..], text) or (text.len > 0 and matches(pattern, text[1..])),
        '?' => text.len > 0 and matches(pattern[1..], text[1..]),
        else => text.len > 0 and text[0] == pattern[0] and matches(pattern[1..], text[1..]),
    };
}
// #endregion keys

/// Runs `line` (an inline command) and returns the reply, for the tests.
fn ask(store: *Store, reply: *Writer.Allocating, line: []const u8) ![]const u8 {
    reply.clearRetainingCapacity();
    var words: std.ArrayList([]const u8) = .empty;
    defer words.deinit(std.testing.allocator);
    var it = std.mem.tokenizeScalar(u8, line, ' ');
    while (it.next()) |w| try words.append(std.testing.allocator, w);
    try run(std.testing.io, store, &reply.writer, words.items);
    return reply.written();
}

test "replies, byte for byte, as Redis 6.2 gave them" {
    var store: Store = .{ .gpa = std.testing.allocator };
    defer store.deinit();
    var r: Writer.Allocating = .init(std.testing.allocator);
    defer r.deinit();
    const cases = [_]struct { []const u8, []const u8 }{
        .{ "SET n 01", "+OK\r\n" },                                .{ "INCR n", "-ERR value is not an integer or out of range\r\n" },
        .{ "SET n +5", "+OK\r\n" },                                .{ "INCR n", "-ERR value is not an integer or out of range\r\n" },
        .{ "SET n -0", "+OK\r\n" },                                .{ "INCR n", "-ERR value is not an integer or out of range\r\n" },
        .{ "SET n 9223372036854775807", "+OK\r\n" },               .{ "INCR n", "-ERR increment or decrement would overflow\r\n" },
        .{ "SET n -9223372036854775808", "+OK\r\n" },              .{ "DECR n", "-ERR increment or decrement would overflow\r\n" },
        .{ "SET n 5", "+OK\r\n" },                                 .{ "INCRBY n abc", "-ERR value is not an integer or out of range\r\n" },
        .{ "INCRBY n 01", "-ERR value is not an integer or out of range\r\n" }, .{ "INCRBY n -3", ":2\r\n" },
        .{ "INCR nope", ":1\r\n" },                                .{ "GET nope", "$1\r\n1\r\n" },
        .{ "SET a 1 2", "-ERR syntax error\r\n" },                 .{ "SET a", "-ERR wrong number of arguments for 'set' command\r\n" },
        .{ "DEL", "-ERR wrong number of arguments for 'del' command\r\n" }, .{ "DEL a a b", ":0\r\n" },
        .{ "SET a 1", "+OK\r\n" },                                 .{ "EXISTS a a b", ":2\r\n" },
        .{ "MGET a b", "*2\r\n$1\r\n1\r\n$-1\r\n" },               .{ "MGET", "-ERR wrong number of arguments for 'mget' command\r\n" },
        .{ "GET a b", "-ERR wrong number of arguments for 'get' command\r\n" },
        .{ "set A 1", "+OK\r\n" },                                 .{ "get a", "$1\r\n1\r\n" },
        .{ "FOO bar", "-ERR unknown command `FOO`, with args beginning with: `bar`, \r\n" },
    };
    for (cases) |c| try std.testing.expectEqualStrings(c[1], try ask(&store, &r, c[0]));
}

test "KEYS matches globs, as Redis did" {
    var store: Store = .{ .gpa = std.testing.allocator };
    defer store.deinit();
    for ([_][]const u8{ "n", "nope", "a" }) |k| try store.set(k, "1");
    try std.testing.expect(matches("n*", "nope") and matches("n*", "n") and !matches("n*", "a"));
    try std.testing.expect(matches("?", "a") and !matches("?", "nope"));
    try std.testing.expect(matches("*o*e", "nope") and !matches("*o*x", "nope"));
    var r: Writer.Allocating = .init(std.testing.allocator);
    defer r.deinit();
    try std.testing.expect(std.mem.startsWith(u8, try ask(&store, &r, "KEYS *"), "*3\r\n"));
    try std.testing.expect(std.mem.startsWith(u8, try ask(&store, &r, "KEYS n*"), "*2\r\n"));
}
