//! References: names for commits. A branch is a file, .git/refs/heads/main, holding a commit's id; HEAD says which
//! branch you're on ("ref: refs/heads/main"). Committing writes the new commit's id into the branch's file.

const std = @import("std");
const object = @import("object.zig");
const Io = std.Io;

// #region head
/// The branch HEAD points at, as a path inside .git: "refs/heads/main".
pub fn headBranch(io: Io, git_dir: Io.Dir, buffer: []u8) ![]const u8 {
    const head = try git_dir.readFile(io, "HEAD", buffer);
    const trimmed = std.mem.trimEnd(u8, head, "\n");
    if (!std.mem.startsWith(u8, trimmed, "ref: ")) return error.DetachedHead; // zit always works on a branch
    return trimmed["ref: ".len..];
}

/// The commit a branch points at, or null for a branch with no commits yet. A packed repository keeps its branches
/// in one file, packed-refs ("<id> refs/heads/main" a line), so that's looked in when the branch's own file isn't there.
pub fn read(io: Io, git_dir: Io.Dir, branch: []const u8) !?object.Id {
    var buffer: [64]u8 = undefined;
    if (git_dir.readFile(io, branch, &buffer)) |text| {
        return try object.parseHex(std.mem.trimEnd(u8, text, "\n"));
    } else |err| if (err != error.FileNotFound) return err;
    // #region packed-refs
    var packed_buffer: [64 * 1024]u8 = undefined;
    const packed_refs = git_dir.readFile(io, "packed-refs", &packed_buffer) catch |err| return if (err == error.FileNotFound) null else err;
    var lines = std.mem.splitScalar(u8, packed_refs, '\n');
    while (lines.next()) |line| {
        if (line.len < 42 or line[0] == '#' or line[0] == '^') continue; // comments, and peeled tags
        if (std.mem.eql(u8, line[41..], branch)) return try object.parseHex(line[0..40]);
    }
    return null;
    // #endregion packed-refs
}
// #endregion head

// #region update
/// Points a branch at a commit: written beside it, then renamed over it, so a crash leaves the old id or the new one
/// (the temp-and-rename from Part 8, and from the key-value database's compaction).
pub fn update(io: Io, git_dir: Io.Dir, branch: []const u8, id: object.Id) !void {
    var line: [41]u8 = undefined;
    @memcpy(line[0..40], &object.hex(id));
    line[40] = '\n';
    var tmp_name: [256]u8 = undefined;
    const tmp = try std.fmt.bufPrint(&tmp_name, "{s}.lock", .{branch}); // git's own name for it
    try git_dir.writeFile(io, .{ .sub_path = tmp, .data = &line });
    try git_dir.rename(tmp, git_dir, branch, io);
}
// #endregion update

test "a branch with no commits, then one" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, "refs/heads");
    try tmp.dir.writeFile(io, .{ .sub_path = "HEAD", .data = "ref: refs/heads/main\n" });
    var buffer: [256]u8 = undefined;
    const branch = try headBranch(io, tmp.dir, &buffer);
    try std.testing.expectEqualStrings("refs/heads/main", branch);
    try std.testing.expectEqual(@as(?object.Id, null), try read(io, tmp.dir, branch));
    const id = object.hash(.blob, "x");
    try update(io, tmp.dir, branch, id);
    try std.testing.expectEqual(id, (try read(io, tmp.dir, branch)).?);
}
