//! Group commit across clients: one task fsyncs, and every client waiting when it starts is covered by that one
//! fsync. With appendfsync always, a reply is sent only after the change it reports is on the disk.

const std = @import("std");
const Io = std.Io;

// #region committer
/// A committer for any `Disk` with a `sync()` method: kv's Db in the server, a slow fake in the tests.
pub fn Committer(comptime Disk: type) type {
    return struct {
        const Self = @This();

        mutex: Io.Mutex = .init,
        /// Signalled when a client has written: the syncing task has work.
        written_cond: Io.Condition = .init,
        /// Broadcast when an fsync finishes: waiting clients check whether it covered them.
        synced_cond: Io.Condition = .init,
        /// How many writes have been registered, and how many of those are known to be on the disk.
        written: u64 = 0,
        synced: u64 = 0,
        // #endregion committer

        // #region wait
        /// Registers that this client has written (its changes are in the file already), then waits until an fsync
        /// that started after that has finished.
        pub fn waitForDisk(c: *Self, io: Io) !void {
            try c.mutex.lock(io);
            defer c.mutex.unlock(io);
            c.written += 1;
            const mine = c.written;
            c.written_cond.signal(io);
            while (c.synced < mine) try c.synced_cond.wait(io, &c.mutex);
        }
        // #endregion wait

        // #region run
        /// The syncing task: wait for writes, take how many there are now, fsync once for all of them, tell everyone.
        /// Writes registered during the fsync wait for the next one, together.
        pub fn run(c: *Self, io: Io, disk: *Disk) !void {
            while (true) {
                const target = blk: {
                    try c.mutex.lock(io);
                    defer c.mutex.unlock(io);
                    while (c.written == c.synced) try c.written_cond.wait(io, &c.mutex);
                    break :blk c.written;
                };
                try disk.sync(); // the slow part, with the mutex free: more clients can register meanwhile
                try c.mutex.lock(io);
                defer c.mutex.unlock(io);
                c.synced = target;
                c.synced_cond.broadcast(io);
            }
        }
        // #endregion run
    };
}

/// A disk for the tests: counts its fsyncs, each taking 20 ms.
const SlowDisk = struct {
    io: Io,
    syncs: std.atomic.Value(u32) = .init(0),
    fn sync(d: *SlowDisk) !void {
        try d.io.sleep(.fromMilliseconds(20), .awake);
        _ = d.syncs.fetchAdd(1, .monotonic);
    }
};

fn client(c: *Committer(SlowDisk), io: Io) anyerror!void {
    try c.waitForDisk(io);
}

test "many clients waiting at once share a few fsyncs, and every one is answered" {
    const io = std.testing.io;
    var c: Committer(SlowDisk) = .{};
    var disk: SlowDisk = .{ .io = io };
    var syncing = try io.concurrent(Committer(SlowDisk).run, .{ &c, io, &disk });
    defer syncing.cancel(io) catch {};
    var clients: [20]Io.Future(anyerror!void) = undefined;
    for (&clients) |*f| f.* = try io.concurrent(client, .{ &c, io });
    for (&clients) |*f| try f.await(io);
    try std.testing.expectEqual(@as(u64, 20), c.synced);
    try std.testing.expect(disk.syncs.load(.monotonic) < 20); // fewer fsyncs than writes: grouped
}
