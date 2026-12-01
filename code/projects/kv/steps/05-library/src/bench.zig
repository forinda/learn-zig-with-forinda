//! What compaction gains and costs: 10 000 keys each written 10 times, then compacted.
//! `zig build bench -Doptimize=ReleaseFast` (it writes bench.kv in this folder, and deletes it after).

const std = @import("std");
const kv = @import("kv");
const Db = kv.Db;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const dir = std.Io.Dir.cwd();
    defer dir.deleteFile(io, "bench.kv") catch {};
    var db: Db = try .open(io, init.gpa, dir, "bench.kv", .{ .sync = false });
    defer db.close();
    var key: [16]u8 = undefined;
    var value: [32]u8 = undefined;
    for (0..10) |round| for (0..10_000) |i| {
        try db.put(try std.fmt.bufPrint(&key, "user:{d}", .{i}), try std.fmt.bufPrint(&value, "{d} points", .{round * i}));
    };
    std.debug.print("before: {d} KB, {d} KB of it garbage\n", .{ db.end / 1000, db.garbage() / 1000 });
    const start = std.Io.Timestamp.now(io, .awake);
    try db.compact();
    const ms = @divTrunc(start.untilNow(io, .awake).toNanoseconds(), 1_000_000);
    std.debug.print("after:  {d} KB, compacted in {d} ms\n", .{ db.end / 1000, ms });
}
