//! The commands zedis knows: a table from name to function, and the rules every command shares.

const std = @import("std");
const resp = @import("resp.zig");
const Store = @import("store.zig").Store;
const Writer = std.Io.Writer;
const Args = []const []const u8;

/// What every command gets: the data, where its reply goes, and the time it runs at (ms since 1970).
const Ctx = struct { store: *Store, reply: *Writer, now: i64 };

// #region table
const Command = struct {
    name: []const u8,
    /// As Redis counts it, the name included: 2 means exactly two (`GET key`), -2 at least two (`DEL key ...`).
    arity: i32,
    run: *const fn (c: Ctx, args: Args) anyerror!void,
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
    .{ .name = "expire", .arity = 3, .run = expire },
    .{ .name = "pexpire", .arity = 3, .run = pexpire },
    .{ .name = "ttl", .arity = 2, .run = ttl },
    .{ .name = "pttl", .arity = 2, .run = pttl },
    .{ .name = "persist", .arity = 2, .run = persist },
    .{ .name = "dbsize", .arity = 1, .run = dbsize },
};
// #endregion table

// #region run
/// Answers one command into `reply`. The store is locked for the command's whole run, and nothing in here writes
/// to the network, so the lock is never held while a slow client is being sent its reply.
/// Returns whether the command wrote to the disk.
pub fn run(io: std.Io, store: *Store, reply: *Writer, args: Args, now: i64) !bool {
    const cmd = for (table) |c| {
        if (std.ascii.eqlIgnoreCase(c.name, args[0])) break c;
    } else {
        try unknown(reply, args);
        return false;
    };
    const n: i32 = @intCast(@min(args.len, std.math.maxInt(i32)));
    if ((cmd.arity > 0 and n != cmd.arity) or (cmd.arity < 0 and n < -cmd.arity)) {
        try reply.print("-ERR wrong number of arguments for '{s}' command\r\n", .{cmd.name});
        return false;
    }
    try store.mutex.lock(io);
    defer store.mutex.unlock(io);
    const before = store.writes;
    try cmd.run(.{ .store = store, .reply = reply, .now = now }, args);
    return store.writes != before;
}
// #endregion run

fn unknown(reply: *Writer, args: Args) !void {
    try reply.print("-ERR unknown command `{s}`, with args beginning with: ", .{args[0]});
    for (args[1..]) |arg| try reply.print("`{s}`, ", .{arg});
    try reply.writeAll("\r\n");
}

fn ping(c: Ctx, args: Args) !void {
    if (args.len > 2) return c.reply.writeAll("-ERR wrong number of arguments for 'ping' command\r\n");
    return if (args.len == 2) resp.bulk(c.reply, args[1]) else resp.simple(c.reply, "PONG");
}

fn echo(c: Ctx, args: Args) !void {
    try resp.bulk(c.reply, args[1]);
}

// #region set
/// SET key value [EX seconds | PX milliseconds]
fn set(c: Ctx, args: Args) !void {
    var expires_at: ?i64 = null;
    if (args.len == 5) {
        const ms: i64 = if (std.ascii.eqlIgnoreCase(args[3], "EX")) 1000 else if (std.ascii.eqlIgnoreCase(args[3], "PX")) 1 else return resp.err(c.reply, "ERR syntax error");
        const n = integer(args[4]) orelse return resp.err(c.reply, "ERR value is not an integer or out of range");
        if (n <= 0 or n > std.math.maxInt(i64) / 1000) return resp.err(c.reply, "ERR invalid expire time in set");
        expires_at = c.now +| n * ms;
    } else if (args.len != 3) return resp.err(c.reply, "ERR syntax error");
    try c.store.set(args[1], args[2], expires_at);
    try resp.simple(c.reply, "OK");
}
// #endregion set

fn get(c: Ctx, args: Args) !void {
    try resp.bulk(c.reply, try c.store.get(args[1], c.now));
}

fn del(c: Ctx, args: Args) !void {
    var removed: i64 = 0;
    for (args[1..]) |key| removed += @intFromBool(try c.store.get(key, c.now) != null and try c.store.remove(key));
    try resp.int(c.reply, removed);
}

fn exists(c: Ctx, args: Args) !void {
    var found: i64 = 0; // a key named twice counts twice, as in Redis
    for (args[1..]) |key| found += @intFromBool(try c.store.get(key, c.now) != null);
    try resp.int(c.reply, found);
}

fn mget(c: Ctx, args: Args) !void {
    try resp.array(c.reply, args.len - 1);
    for (args[1..]) |key| try resp.bulk(c.reply, try c.store.get(key, c.now));
}

/// Enough for redis-cli, which asks for the list of commands when it starts: an empty list.
fn command(c: Ctx, _: Args) !void {
    try resp.array(c.reply, 0);
}

// #region incr
fn incr(c: Ctx, args: Args) !void {
    try addTo(c, args[1], 1);
}
fn decr(c: Ctx, args: Args) !void {
    try addTo(c, args[1], -1);
}
fn incrby(c: Ctx, args: Args) !void {
    const by = integer(args[2]) orelse return resp.err(c.reply, "ERR value is not an integer or out of range");
    try addTo(c, args[1], by);
}
fn decrby(c: Ctx, args: Args) !void {
    const by = integer(args[2]) orelse return resp.err(c.reply, "ERR value is not an integer or out of range");
    if (by == std.math.minInt(i64)) return resp.err(c.reply, "ERR decrement would overflow");
    try addTo(c, args[1], -by);
}

/// The key's number plus `by`, stored back as text: Redis keeps numbers as strings, and counts in them. The key's
/// expiry (if it has one) stays.
fn addTo(c: Ctx, key: []const u8, by: i64) !void {
    const now = if (try c.store.get(key, c.now)) |v| integer(v) orelse return resp.err(c.reply, "ERR value is not an integer or out of range") else 0;
    const sum, const overflow = @addWithOverflow(now, by);
    if (overflow == 1) return resp.err(c.reply, "ERR increment or decrement would overflow");
    var text: [20]u8 = undefined;
    try c.store.replace(key, std.fmt.bufPrint(&text, "{d}", .{sum}) catch unreachable);
    try resp.int(c.reply, sum);
}

/// A whole number written the one way Redis writes it: no `+`, no leading zeros, no `-0`. Null for anything else.
fn integer(text: []const u8) ?i64 {
    if (text.len == 0 or text.len > 20 or text[0] == '+') return null;
    const digits = if (text[0] == '-') text[1..] else text;
    if (digits.len == 0 or (digits[0] == '0' and (digits.len > 1 or text[0] == '-'))) return null;
    return std.fmt.parseInt(i64, text, 10) catch null;
}
// #endregion incr

// #region expire
fn expire(c: Ctx, args: Args) !void {
    try expireIn(c, args, 1000);
}
fn pexpire(c: Ctx, args: Args) !void {
    try expireIn(c, args, 1);
}
/// EXPIRE key seconds, PEXPIRE key milliseconds: 1 if the key exists (a time already past deletes it), else 0.
fn expireIn(c: Ctx, args: Args, ms: i64) !void {
    const n = integer(args[2]) orelse return resp.err(c.reply, "ERR value is not an integer or out of range");
    try resp.int(c.reply, @intFromBool(try c.store.expire(args[1], c.now +| (n *| ms), c.now)));
}

/// TTL rounds to the nearest second, as Redis does: 1.5 s left is 2, 1.38 s is 1.
fn ttl(c: Ctx, args: Args) !void {
    const left = try c.store.ttl(args[1], c.now);
    try resp.int(c.reply, if (left < 0) left else @divFloor(left + 500, 1000));
}
fn pttl(c: Ctx, args: Args) !void {
    try resp.int(c.reply, try c.store.ttl(args[1], c.now));
}
fn persist(c: Ctx, args: Args) !void {
    try resp.int(c.reply, @intFromBool(try c.store.persist(args[1], c.now)));
}
// #endregion expire

/// How many keys there are, counting expired ones the sweep hasn't reached yet (as Redis does).
fn dbsize(c: Ctx, _: Args) !void {
    try resp.int(c.reply, c.store.map.count());
}

// #region keys
fn keys(c: Ctx, args: Args) !void {
    var found: std.ArrayList([]const u8) = .empty;
    defer found.deinit(c.store.gpa);
    var all = c.store.map.keyIterator();
    while (all.next()) |key| {
        const expired = if (c.store.expires.get(key.*)) |at| at <= c.now else false; // gone, though not yet swept
        if (!expired and matches(args[1], key.*)) try found.append(c.store.gpa, key.*);
    }
    try resp.array(c.reply, found.items.len);
    for (found.items) |key| try resp.bulk(c.reply, key);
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
    return askAt(store, reply, line, 0);
}

fn askAt(store: *Store, reply: *Writer.Allocating, line: []const u8, now: i64) ![]const u8 {
    reply.clearRetainingCapacity();
    var words: std.ArrayList([]const u8) = .empty;
    defer words.deinit(std.testing.allocator);
    var it = std.mem.tokenizeScalar(u8, line, ' ');
    while (it.next()) |w| try words.append(std.testing.allocator, w);
    _ = try run(std.testing.io, store, &reply.writer, words.items, now);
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
    for ([_][]const u8{ "n", "nope", "a" }) |k| try store.set(k, "1", null);
    try std.testing.expect(matches("n*", "nope") and matches("n*", "n") and !matches("n*", "a"));
    try std.testing.expect(matches("?", "a") and !matches("?", "nope"));
    try std.testing.expect(matches("*o*e", "nope") and !matches("*o*x", "nope"));
    var r: Writer.Allocating = .init(std.testing.allocator);
    defer r.deinit();
    try std.testing.expect(std.mem.startsWith(u8, try ask(&store, &r, "KEYS *"), "*3\r\n"));
    try std.testing.expect(std.mem.startsWith(u8, try ask(&store, &r, "KEYS n*"), "*2\r\n"));
}

test "expiring keys, as Redis 6.2 answered (the clock moved by hand)" {
    var store: Store = .{ .gpa = std.testing.allocator };
    defer store.deinit();
    var r: Writer.Allocating = .init(std.testing.allocator);
    defer r.deinit();
    const cases = [_]struct { i64, []const u8, []const u8 }{
        .{ 0, "SET k v EX 10", "+OK\r\n" },                   .{ 240, "TTL k", ":10\r\n" },
        .{ 240, "PTTL k", ":9760\r\n" },                      .{ 0, "SET k v PX 1500", "+OK\r\n" },
        .{ 120, "TTL k", ":1\r\n" },                          .{ 0, "SET k v EX 0", "-ERR invalid expire time in set\r\n" },
        .{ 0, "SET k v EX -5", "-ERR invalid expire time in set\r\n" }, .{ 0, "SET k v EX abc", "-ERR value is not an integer or out of range\r\n" },
        .{ 0, "SET k v EX", "-ERR syntax error\r\n" },        .{ 0, "SET k v EX 10 PX 100", "-ERR syntax error\r\n" },
        .{ 0, "SET k v ex 10", "+OK\r\n" },                   .{ 0, "TTL missing", ":-2\r\n" },
        .{ 0, "SET p v", "+OK\r\n" },                         .{ 0, "TTL p", ":-1\r\n" },
        .{ 0, "EXPIRE p 100", ":1\r\n" },                     .{ 0, "TTL p", ":100\r\n" },
        .{ 0, "EXPIRE missing 10", ":0\r\n" },                .{ 0, "PERSIST p", ":1\r\n" },
        .{ 0, "PERSIST p", ":0\r\n" },                        .{ 0, "TTL p", ":-1\r\n" },
        .{ 0, "EXPIRE p -1", ":1\r\n" },                      .{ 0, "GET p", "$-1\r\n" },
        .{ 0, "EXISTS p", ":0\r\n" },                         .{ 0, "SET q 5 EX 100", "+OK\r\n" },
        .{ 0, "INCR q", ":6\r\n" },                           .{ 0, "TTL q", ":100\r\n" },
        .{ 0, "SET q 6", "+OK\r\n" },                         .{ 0, "TTL q", ":-1\r\n" },
        .{ 0, "PEXPIRE q 2000", ":1\r\n" },                   .{ 120, "PTTL q", ":1880\r\n" },
        .{ 0, "EXPIRE q abc", "-ERR value is not an integer or out of range\r\n" }, .{ 0, "SET r v PX 100", "+OK\r\n" },
        .{ 300, "GET r", "$-1\r\n" },                         .{ 300, "TTL r", ":-2\r\n" },
    };
    for (cases) |c| try std.testing.expectEqualStrings(c[2], try askAt(&store, &r, c[1], 1_000_000 + c[0]));
}

test "KEYS doesn't list a key whose time has passed, even before it's swept" {
    var store: Store = .{ .gpa = std.testing.allocator };
    defer store.deinit();
    var r: Writer.Allocating = .init(std.testing.allocator);
    defer r.deinit();
    _ = try askAt(&store, &r, "SET a 1 PX 100", 0);
    _ = try askAt(&store, &r, "SET b 1", 0);
    try std.testing.expectEqualStrings("*1\r\n$1\r\nb\r\n", try askAt(&store, &r, "KEYS *", 200));
}

