//! zedis: a server that speaks Redis's protocol, so redis-cli can talk to it. Its data is kept in zedis.kv.
//!
//!     zig build run -- --port 6380
//!     redis-cli -p 6380 PING

const std = @import("std");
const net = std.Io.net;
const kv = @import("kv");
const resp = @import("resp.zig");
const commands = @import("commands.zig");
const Store = @import("store.zig").Store;
const Committer = @import("commit.zig").Committer(kv.Db);

const usage =
    \\usage: zedis --port <port> [--appendfsync always|everysec|no] [--file zedis.kv]
    \\  6379 is Redis's own port; to run beside a real Redis, try 6380.
    \\
;

// #region options
/// When a change reaches the disk, as Redis's appendfsync setting says it: before the reply (always), within a
/// second (everysec, Redis's default), or whenever the operating system gets to it (no).
const Fsync = enum { always, everysec, no };
const Options = struct { port: u16, fsync: Fsync = .everysec, file: []const u8 = "zedis.kv" };
// #endregion options

fn parseArgs(args: []const [:0]const u8) !Options {
    var port: ?u16 = null;
    var options: Options = .{ .port = 0 };
    var i: usize = 1;
    while (i + 1 < args.len) : (i += 2) {
        if (std.mem.eql(u8, args[i], "--port")) {
            port = try std.fmt.parseInt(u16, args[i + 1], 10);
        } else if (std.mem.eql(u8, args[i], "--appendfsync")) {
            options.fsync = std.meta.stringToEnum(Fsync, args[i + 1]) orelse return error.Usage;
        } else if (std.mem.eql(u8, args[i], "--file")) {
            options.file = args[i + 1];
        } else return error.Usage;
    }
    if (i != args.len) return error.Usage;
    options.port = port orelse return error.Usage;
    return options;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [256]u8 = undefined;
    var stderr: std.Io.File.Writer = .init(.stderr(), io, &buffer);
    const log = &stderr.interface;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &.{});
    const options = parseArgs(try init.minimal.args.toSlice(init.arena.allocator())) catch return stdout.interface.writeAll(usage);

    // #region open
    // kv never fsyncs on its own: appendfsync decides when (always: the committer, for every client at once).
    var disk: kv.Db = try .open(io, init.gpa, std.Io.Dir.cwd(), options.file, .{ .sync = false });
    defer disk.close();
    var store: Store = .{ .gpa = init.gpa };
    defer store.deinit();
    try store.load(&disk, now(io));
    if (disk.garbage() > disk.end / 2) try disk.compact(); // mostly old values: start with a fresh log
    try log.print("zedis: {d} keys from {s} (appendfsync {s})\n", .{ store.map.count(), options.file, @tagName(options.fsync) });
    // #endregion open

    // Only this computer can connect: a database open to the network is a decision, not a default.
    var server = try (try net.IpAddress.parse("127.0.0.1", options.port)).listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    try log.print("zedis listening on 127.0.0.1:{d}\n", .{options.port});
    try log.flush();
    var sweeping = try io.concurrent(sweep, .{ io, &store });
    defer sweeping.cancel(io) catch {};
    var syncing = try io.concurrent(syncEverySecond, .{ io, &disk, options.fsync == .everysec });
    defer syncing.cancel(io) catch {};
    var committer: Committer = .{};
    var committing = try io.concurrent(Committer.run, .{ &committer, io, &disk });
    defer committing.cancel(io) catch {};
    var shared: Shared = .{ .store = &store, .committer = if (options.fsync == .always) &committer else null };
    try serve(io, init.gpa, &server, &shared);
}

// #region everysec
/// appendfsync everysec: once a second, everything written so far goes to the disk. A power cut loses at most about
/// a second of changes, and no client waits for the disk.
fn syncEverySecond(io: std.Io, disk: *kv.Db, on: bool) !void {
    if (!on) return;
    while (true) {
        try io.sleep(.fromSeconds(1), .awake);
        try disk.sync();
    }
}
// #endregion everysec

// #region serve
/// Accepts clients until cancelled, each served by a task of its own.
/// What every client's task shares: the data, and (with appendfsync always) the task that fsyncs for all of them.
const Shared = struct { store: *Store, committer: ?*Committer = null };

fn serve(io: std.Io, gpa: std.mem.Allocator, server: *net.Server, shared: *Shared) !void {
    var clients: std.Io.Group = .init;
    defer clients.cancel(io);
    while (true) {
        const stream = try server.accept(io);
        clients.concurrent(io, serveClient, .{ io, gpa, stream, shared }) catch stream.close(io);
    }
}
// #endregion serve

/// The time, in milliseconds since 1970: the real clock, because expiry times are moments in the world, saved to the
/// disk, and must mean the same after a restart.
fn now(io: std.Io) i64 {
    return @intCast(std.Io.Timestamp.now(io, .real).toMilliseconds());
}

// #region sweep
/// Ten times a second, deletes some of the expired keys nobody has asked for, so they don't fill memory.
fn sweep(io: std.Io, store: *Store) !void {
    var prng: std.Random.DefaultPrng = .init(@bitCast(now(io)));
    while (true) {
        try io.sleep(.fromMilliseconds(100), .awake);
        try store.mutex.lock(io);
        defer store.mutex.unlock(io);
        _ = store.sweep(now(io), prng.random()) catch {}; // a disk error: the keys stay, and the next sweep tries again
    }
}
// #endregion sweep

// #region client
/// One client, from connecting to leaving: read a command, answer it, again. Errors end this connection only.
fn serveClient(io: std.Io, gpa: std.mem.Allocator, stream: net.Stream, shared: *Shared) void {
    defer stream.close(io);
    var read_buf: [64 * 1024]u8 = undefined; // also the longest inline command, as in Redis
    var write_buf: [16 * 1024]u8 = undefined; // replies past this go out as it fills: a slow reader slows only itself
    var reader = stream.reader(io, &read_buf);
    var writer = stream.writer(io, &write_buf);
    const in = &reader.interface;
    const out = &writer.interface;
    var parser: resp.Parser = .{ .in = in };
    var arena: std.heap.ArenaAllocator = .init(gpa); // one command's arguments, freed before the next
    defer arena.deinit();
    var reply: std.Io.Writer.Allocating = .init(gpa); // one command's reply, built while the store is locked
    defer reply.deinit();
    var wrote = false; // since the last flush: something a reply must wait for the disk for (appendfsync always)
    while (true) {
        _ = arena.reset(.retain_capacity);
        const args = parser.next(arena.allocator()) catch |err| {
            if (err == error.Protocol) parser.writeProblem(out) catch {};
            out.flush() catch {};
            return; // a protocol error closes the connection, as in Redis; anything else, it's already broken
        } orelse return;
        reply.clearRetainingCapacity();
        const changed = commands.run(io, shared.store, &reply.writer, args, now(io)) catch |err| blk: {
            // Most likely the disk: the change wasn't made (memory is only changed after the disk), so say so.
            reply.clearRetainingCapacity();
            reply.writer.print("-ERR {s}\r\n", .{@errorName(err)}) catch return;
            break :blk false;
        };
        wrote = wrote or changed;
        out.writeAll(reply.written()) catch return; // the store is unlocked again: a slow client only waits for itself
        // #region pipeline
        // More commands already here (a pipeline): answer them too before sending anything. One write for all the
        // replies, and one wait for the disk for all the changes.
        if (in.bufferedLen() > 0) continue;
        if (wrote) if (shared.committer) |c| c.waitForDisk(io) catch return;
        wrote = false;
        out.flush() catch return;
        // #endregion pipeline
    }
}
// #endregion client

test {
    _ = resp;
    _ = @import("commit.zig");
    _ = commands;
    _ = @import("store.zig");
}

/// A client for the tests: sends raw bytes, reads raw replies (CI has no redis-cli).
const TestClient = struct {
    stream: net.Stream,
    rbuf: [4096]u8 = undefined,
    wbuf: [4096]u8 = undefined,
    r: net.Stream.Reader = undefined,
    w: net.Stream.Writer = undefined,

    fn connect(c: *TestClient, port: u16) !void {
        const io = std.testing.io;
        c.stream = try (try net.IpAddress.parse("127.0.0.1", port)).connect(io, .{ .mode = .stream });
        c.r = c.stream.reader(io, &c.rbuf);
        c.w = c.stream.writer(io, &c.wbuf);
    }

    /// Sends `bytes` and returns exactly `want.len` bytes of reply, to compare with `want`.
    fn ask(c: *TestClient, bytes: []const u8, want: []const u8) !void {
        try c.w.interface.writeAll(bytes);
        try c.w.interface.flush();
        try std.testing.expectEqualStrings(want, try c.r.interface.take(want.len));
    }
};

test "over real connections: two clients see each other's writes; a protocol error closes only its own" {
    const io = std.testing.io;
    var server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    var store: Store = .{ .gpa = std.testing.allocator };
    defer store.deinit();
    var shared: Shared = .{ .store = &store };
    var serving = try io.concurrent(serve, .{ io, std.testing.allocator, &server, &shared });
    defer serving.cancel(io) catch {};
    const port = server.socket.address.getPort();
    var a: TestClient = .{ .stream = undefined };
    try a.connect(port);
    defer a.stream.close(io);
    var b: TestClient = .{ .stream = undefined };
    try b.connect(port);
    defer b.stream.close(io);
    try a.ask("*3\r\n$3\r\nSET\r\n$6\r\ncolour\r\n$4\r\nblue\r\n", "+OK\r\n");
    try b.ask("*2\r\n$3\r\nGET\r\n$6\r\ncolour\r\n", "$4\r\nblue\r\n");
    try b.ask("INCR visits\r\n", ":1\r\n");
    try a.ask("INCR visits\r\n", ":2\r\n");
    try b.ask("*1\r\n$-5\r\n", "-ERR Protocol error: invalid bulk length\r\n");
    try std.testing.expectError(error.EndOfStream, b.r.interface.takeByte());
    try a.ask("GET visits\r\n", "$1\r\n2\r\n");
}

// #region test-pipeline
test "a pipeline of 1000 commands in one write: every reply, in order; and a reply bigger than the write buffer" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var server = try (try net.IpAddress.parse("127.0.0.1", 0)).listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    var store: Store = .{ .gpa = gpa };
    defer store.deinit();
    var shared: Shared = .{ .store = &store };
    var serving = try io.concurrent(serve, .{ io, gpa, &server, &shared });
    defer serving.cancel(io) catch {};
    var c: TestClient = .{ .stream = undefined };
    try c.connect(server.socket.address.getPort());
    defer c.stream.close(io);
    var pipeline: std.Io.Writer.Allocating = .init(gpa);
    defer pipeline.deinit();
    var want: std.Io.Writer.Allocating = .init(gpa);
    defer want.deinit();
    for (1..1001) |i| {
        try pipeline.writer.writeAll("INCR n\r\n");
        try want.writer.print(":{d}\r\n", .{i});
    }
    const big = try gpa.alloc(u8, 100_000);
    defer gpa.free(big);
    @memset(big, 'x');
    try pipeline.writer.print("*3\r\n$3\r\nSET\r\n$4\r\nbig1\r\n${d}\r\n{s}\r\nGET big1\r\n", .{ big.len, big });
    try want.writer.print("+OK\r\n${d}\r\n{s}\r\n", .{ big.len, big });
    try c.w.interface.writeAll(pipeline.written());
    try c.w.interface.flush();
    const got = try c.r.interface.readAlloc(gpa, want.written().len);
    defer gpa.free(got);
    try std.testing.expectEqualStrings(want.written(), got);
}
// #endregion test-pipeline
