//! What waiting for the disk costs: 1000 changes written with an fsync each, in batches with one fsync per batch, and
//! with none. `zig build bench -Doptimize=ReleaseFast`, run on a real disk (on tmpfs, fsync costs nothing). It
//! writes bench.kv in this folder, and deletes it after.

const std = @import("std");
const Db = @import("db.zig").Db;
const Record = @import("log.zig").Record;

const changes = 1000;

/// `changes` puts, in batches of `batch`, each batch one write (and one fsync if `sync`); microseconds per put.
fn timePuts(io: std.Io, gpa: std.mem.Allocator, sync: bool, batch: usize) !i96 {
    const dir = std.Io.Dir.cwd();
    defer dir.deleteFile(io, "bench.kv") catch {};
    var db: Db = try .open(io, gpa, dir, "bench.kv", .{ .sync = sync });
    defer db.close();
    var keys: [changes][16]u8 = undefined;
    var records: [changes]Record = undefined;
    for (&records, &keys, 0..) |*r, *k, i| r.* = .{ .key = try std.fmt.bufPrint(k, "user:{d}", .{i}), .value = "100 points" };
    const start = std.Io.Timestamp.now(io, .awake);
    var i: usize = 0;
    while (i < changes) : (i += batch) try db.putMany(records[i..@min(i + batch, changes)]);
    return @divTrunc(start.untilNow(io, .awake).toNanoseconds(), changes);
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    // #region measure
    std.debug.print("fsync each put:          {d} ns a put\n", .{try timePuts(io, init.gpa, true, 1)});
    std.debug.print("batches of 10, 1 fsync:  {d} ns a put\n", .{try timePuts(io, init.gpa, true, 10)});
    std.debug.print("batches of 100, 1 fsync: {d} ns a put\n", .{try timePuts(io, init.gpa, true, 100)});
    std.debug.print("no fsync:                {d} ns a put\n", .{try timePuts(io, init.gpa, false, 1)});
    // #endregion measure
}
