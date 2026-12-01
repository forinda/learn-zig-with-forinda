//! Reading a key by scanning the whole log, against reading it through the index:
//! `zig build bench -Doptimize=ReleaseFast` (it writes bench.kv in this folder, and deletes it after).

const std = @import("std");
const log = @import("log.zig");
const Db = @import("db.zig").Db;

const keys = 100_000;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const dir = std.Io.Dir.cwd();
    defer dir.deleteFile(io, "bench.kv") catch {};
    var db: Db = try .open(io, gpa, dir, "bench.kv");
    defer db.close();
    var key: [16]u8 = undefined;
    var value: [32]u8 = undefined;
    for (0..keys) |i| try db.put(try std.fmt.bufPrint(&key, "user:{d}", .{i}), try std.fmt.bufPrint(&value, "{d} points", .{i * 7}));
    std.debug.print("{d} keys, a {d} KB log\n", .{ keys, db.end / 1000 });

    // #region measure
    var prng: std.Random.DefaultPrng = .init(1);
    const scans = 20;
    var start = std.Io.Timestamp.now(io, .awake);
    for (0..scans) |_| {
        var buffer: [64 * 1024]u8 = undefined;
        var reader = db.file.reader(io, &buffer);
        const found = try log.find(&reader.interface, gpa, try std.fmt.bufPrint(&key, "user:{d}", .{prng.random().uintLessThan(u32, keys)}));
        gpa.free(found.?);
    }
    const scan_ns = @divTrunc(start.untilNow(io, .awake).toNanoseconds(), scans);
    const lookups = 100_000;
    start = std.Io.Timestamp.now(io, .awake);
    for (0..lookups) |_| {
        const found = try db.get(gpa, try std.fmt.bufPrint(&key, "user:{d}", .{prng.random().uintLessThan(u32, keys)}));
        gpa.free(found.?);
    }
    const index_ns = @divTrunc(start.untilNow(io, .awake).toNanoseconds(), lookups);
    // #endregion measure
    std.debug.print("one get, reading the whole log: {d} us\n", .{@divTrunc(scan_ns, 1000)});
    std.debug.print("one get, through the index:     {d} ns\n", .{index_ns});
    start = std.Io.Timestamp.now(io, .awake);
    var again: Db = try .open(io, gpa, dir, "bench.kv");
    again.close();
    std.debug.print("opening it (building the index): {d} ms\n", .{@divTrunc(start.untilNow(io, .awake).toNanoseconds(), 1_000_000)});
}
