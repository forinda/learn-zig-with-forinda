//! kv: a key-value database in one file, data.kv, in the folder you run it in.
//!
//!     kv set colour blue
//!     kv get colour
//!     kv del colour

const std = @import("std");
const kv = @import("kv");
const Db = kv.Db;

const path = "data.kv";
const usage = "usage: kv set <key> <value> | kv get <key> | kv del <key> | kv load <count> | kv compact\n";

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 2 or (args.len < 3 and !std.mem.eql(u8, args[1], "compact"))) return out.writeAll(usage);
    var db: Db = Db.open(io, init.gpa, std.Io.Dir.cwd(), path, .{}) catch |err| switch (err) {
        error.Locked => {
            std.debug.print("kv: {s} is open in another program\n", .{path});
            std.process.exit(1);
        },
        else => return err,
    };
    defer db.close();
    if (db.recovered > 0) std.debug.print("recovered: cut {d} bytes of an unfinished record off the end of the log\n", .{db.recovered});

    // #region commands
    if (args.len == 4 and std.mem.eql(u8, args[1], "set")) {
        try db.put(args[2], args[3]);
    } else if (args.len == 3 and std.mem.eql(u8, args[1], "del")) {
        try db.delete(args[2]);
    } else if (args.len == 3 and std.mem.eql(u8, args[1], "load")) {
        // kv load 100000: that many keys, key0 to key99999, as fast as the disk allows
        const n = try std.fmt.parseInt(u32, args[2], 10);
        var key: [16]u8 = undefined;
        for (0..n) |i| try db.put(try std.fmt.bufPrint(&key, "key{d}", .{i}), "some value");
    } else if (args.len == 2 and std.mem.eql(u8, args[1], "compact")) {
        const before = db.end;
        try db.compact();
        try out.print("compacted: {d} bytes -> {d} bytes\n", .{ before, db.end });
    } else if (args.len == 3 and std.mem.eql(u8, args[1], "get")) {
        const value = try db.get(init.gpa, args[2]) orelse return out.writeAll("(not found)\n");
        defer init.gpa.free(value);
        try out.print("{s}\n", .{value});
    } else {
        try out.writeAll(usage);
    }
    // #endregion commands
}

// #region outside
test "the library from outside: only what kv.zig makes public" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var db: kv.Db = try .open(io, gpa, tmp.dir, "data.kv", .{ .sync = false });
    defer db.close();
    try db.putMany(&[_]kv.Change{ .{ .key = "colour", .value = "blue" }, .{ .key = "size", .value = null } });
    const colour = (try db.get(gpa, "colour")).?;
    defer gpa.free(colour);
    try std.testing.expectEqualStrings("blue", colour);
}
// #endregion outside
