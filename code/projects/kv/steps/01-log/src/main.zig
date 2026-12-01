//! kv: a key-value database in one file, data.kv, in the folder you run it in.
//!
//!     kv set colour blue
//!     kv get colour
//!     kv del colour

const std = @import("std");
const log = @import("log.zig");

const path = "data.kv";
const usage = "usage: kv set <key> <value> | kv get <key> | kv del <key>\n";

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const dir = std.Io.Dir.cwd();

    // #region commands
    if (args.len == 4 and std.mem.eql(u8, args[1], "set")) {
        try append(io, dir, args[2], args[3]);
    } else if (args.len == 3 and std.mem.eql(u8, args[1], "del")) {
        try append(io, dir, args[2], null);
    } else if (args.len == 3 and std.mem.eql(u8, args[1], "get")) {
        const value = try get(io, init.gpa, dir, args[2]) orelse {
            try out.writeAll("(not found)\n");
            return;
        };
        defer init.gpa.free(value);
        try out.print("{s}\n", .{value});
    } else {
        try out.writeAll(usage);
    }
    // #endregion commands
}

// #region append
/// Adds one record to the end of the log (creating the file the first time). Nothing already written changes.
fn append(io: std.Io, dir: std.Io.Dir, key: []const u8, value: ?[]const u8) !void {
    const file = try dir.createFile(io, path, .{ .truncate = false });
    defer file.close(io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(io, &buffer);
    try writer.seekTo(try file.length(io)); // after the last record
    try log.write(&writer.interface, key, value);
    try writer.interface.flush();
}
// #endregion append

// #region get
/// The value of `key`, from the whole log; null if it isn't there (or no log has been written yet).
fn get(io: std.Io, gpa: std.mem.Allocator, dir: std.Io.Dir, key: []const u8) !?[]u8 {
    const file = dir.openFile(io, path, .{}) catch |err| return if (err == error.FileNotFound) null else err;
    defer file.close(io);
    var buffer: [4096]u8 = undefined;
    var reader = file.reader(io, &buffer);
    return log.find(&reader.interface, gpa, key);
}
// #endregion get

test {
    _ = log;
}

test "set, get, overwrite and delete, in a real file" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    try std.testing.expectEqual(@as(?[]u8, null), try get(io, gpa, tmp.dir, "colour")); // no file yet
    try append(io, tmp.dir, "colour", "blue");
    try append(io, tmp.dir, "colour", "green");
    const colour = (try get(io, gpa, tmp.dir, "colour")).?;
    defer gpa.free(colour);
    try std.testing.expectEqualStrings("green", colour);
    try append(io, tmp.dir, "colour", null);
    try std.testing.expectEqual(@as(?[]u8, null), try get(io, gpa, tmp.dir, "colour"));
}
