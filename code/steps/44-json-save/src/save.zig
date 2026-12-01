//! The season on disk: what's been raced and who's won, as JSON, written so a crash can't lose it.

const std = @import("std");

// #region season
/// The save format's version: raised whenever the format changes, so an older game can refuse a newer save.
pub const version = 1;
pub const save_file = "save.json";

/// A rider's wins so far.
pub const Win = struct { name: []const u8, wins: u32 };

/// Everything about a season that outlives the program: how many races, and who won what.
pub const Season = struct { version: u32 = version, races: u32, wins: []const Win };
// #endregion season

// #region save
/// Writes `season` to the save file, safely: the JSON goes to a temporary file first, then that file is renamed over
/// the save. A rename replaces the whole file at once, so a crash halfway through writing leaves the old save whole.
pub fn saveSeason(gpa: std.mem.Allocator, io: std.Io, dir: std.Io.Dir, season: Season) !void {
    var json: std.Io.Writer.Allocating = .init(gpa);
    defer json.deinit();
    try std.json.Stringify.value(season, .{ .whitespace = .indent_2 }, &json.writer);
    try dir.writeFile(io, .{ .sub_path = save_file ++ ".tmp", .data = json.written() });
    try dir.rename(save_file ++ ".tmp", dir, save_file, io);
}
// #endregion save

// #region load
/// The saved season, or `null` if there's no save yet. Everything it returns is allocated from `arena`.
pub fn loadSeason(arena: std.mem.Allocator, io: std.Io, dir: std.Io.Dir) !?Season {
    const text = dir.readFileAlloc(io, save_file, arena, .limited(1 << 20)) catch |e| switch (e) {
        error.FileNotFound => return null, // a first season: nothing saved yet
        else => return e,
    };
    // The version first, on its own: a save from a newer game should be refused with a clear reason, not fail
    // somewhere in the middle over a field this game doesn't know.
    const Header = struct { version: u32 };
    const header = std.json.parseFromSliceLeaky(Header, arena, text, .{ .ignore_unknown_fields = true }) catch return error.BadSave;
    if (header.version > version) return error.NewerSave;
    return std.json.parseFromSliceLeaky(Season, arena, text, .{}) catch error.BadSave;
}
// #endregion load

// #region tests
test "a season saved loads back the same" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const wins = [_]Win{ .{ .name = "Heap", .wins = 2 }, .{ .name = "Buffer", .wins = 1 } };
    try saveSeason(std.testing.allocator, io, tmp.dir, .{ .races = 3, .wins = &wins });
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const loaded = (try loadSeason(arena.allocator(), io, tmp.dir)).?;
    try std.testing.expectEqual(@as(u32, 3), loaded.races);
    try std.testing.expectEqualDeep(@as([]const Win, &wins), loaded.wins);
}

test "no save file is no season, not an error" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expect(try loadSeason(arena.allocator(), std.testing.io, tmp.dir) == null);
}

test "a save from a newer game, or not JSON at all, is refused" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try tmp.dir.writeFile(io, .{ .sub_path = save_file, .data = "{\"version\":99,\"races\":1,\"wins\":[]}" });
    try std.testing.expectError(error.NewerSave, loadSeason(arena.allocator(), io, tmp.dir));
    try tmp.dir.writeFile(io, .{ .sub_path = save_file, .data = "races: 3" });
    try std.testing.expectError(error.BadSave, loadSeason(arena.allocator(), io, tmp.dir));
}

test "saving leaves no temporary file behind" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    try saveSeason(std.testing.allocator, io, tmp.dir, .{ .races = 1, .wins = &.{} });
    try std.testing.expectError(error.FileNotFound, tmp.dir.openFile(io, save_file ++ ".tmp", .{}));
}
// #endregion tests
