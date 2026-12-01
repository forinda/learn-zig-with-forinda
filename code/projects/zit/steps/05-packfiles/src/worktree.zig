//! The working folder against the last commit: which files changed, were deleted or are new (status), and how
//! (diff). Both sides are flattened into lists of paths with their ids, sorted, and walked side by side.

const std = @import("std");
const object = @import("object.zig");
const pack = @import("pack.zig");
const tree = @import("tree.zig");
const diff = @import("diff.zig");
const Io = std.Io;
const Allocator = std.mem.Allocator;

// #region file
/// One file, by its path from the top ("src/main.zig"), with its mode and its blob's id.
pub const File = struct { path: []const u8, mode: tree.Mode, id: object.Id };
// #endregion file

fn lessThan(_: void, a: File, b: File) bool {
    return std.mem.lessThan(u8, a.path, b.path);
}

// #region flatten
/// Every file in a committed tree, recursively, sorted by path. Paths are in `arena`.
pub fn committed(io: Io, arena: Allocator, git_dir: Io.Dir, id: object.Id, prefix: []const u8, files: *std.ArrayList(File)) !void {
    const o = try pack.readAny(io, arena, git_dir, id);
    for (try tree.decode(arena, o.content)) |e| {
        const path = if (prefix.len == 0) e.name else try std.fmt.allocPrint(arena, "{s}/{s}", .{ prefix, e.name });
        if (e.mode == .tree) try committed(io, arena, git_dir, e.id, path, files) else try files.append(arena, .{ .path = path, .mode = e.mode, .id = e.id });
    }
}

/// Every file in the working folder, with the id it would have (hashed, not stored), recursively.
pub fn working(io: Io, arena: Allocator, dir: Io.Dir, prefix: []const u8, files: *std.ArrayList(File)) !void {
    var it = dir.iterate();
    while (try it.next(io)) |e| {
        if (std.mem.eql(u8, e.name, ".git")) continue;
        const path = if (prefix.len == 0) try arena.dupe(u8, e.name) else try std.fmt.allocPrint(arena, "{s}/{s}", .{ prefix, e.name });
        switch (e.kind) {
            .file => {
                const content = try dir.readFileAlloc(io, e.name, arena, .limited(1 << 30));
                try files.append(arena, .{ .path = path, .mode = try tree.fileMode(io, dir, e.name), .id = object.hash(.blob, content) });
            },
            .directory => {
                var sub = try dir.openDir(io, e.name, .{ .iterate = true });
                defer sub.close(io);
                try working(io, arena, sub, path, files);
            },
            else => {},
        }
    }
}
// #endregion flatten

pub const Change = struct { kind: enum { modified, deleted, added }, old: ?File, new: ?File };

// #region compare
/// The two sorted lists, walked side by side like a merge: a path on one side only was deleted or added, a path on
/// both with different ids (or modes) was modified.
pub fn compare(arena: Allocator, old: []File, new: []File) ![]Change {
    std.mem.sort(File, old, {}, lessThan);
    std.mem.sort(File, new, {}, lessThan);
    var changes: std.ArrayList(Change) = .empty;
    var i: usize = 0;
    var j: usize = 0;
    while (i < old.len or j < new.len) {
        const order: std.math.Order = if (i == old.len) .gt else if (j == new.len) .lt else std.mem.order(u8, old[i].path, new[j].path);
        switch (order) {
            .lt => {
                try changes.append(arena, .{ .kind = .deleted, .old = old[i], .new = null });
                i += 1;
            },
            .gt => {
                try changes.append(arena, .{ .kind = .added, .old = null, .new = new[j] });
                j += 1;
            },
            .eq => {
                if (!std.mem.eql(u8, &old[i].id, &new[j].id) or old[i].mode != new[j].mode) {
                    try changes.append(arena, .{ .kind = .modified, .old = old[i], .new = new[j] });
                }
                i += 1;
                j += 1;
            },
        }
    }
    return changes.items;
}
// #endregion compare

/// `git status --short`, for a repository with no staging area: changes to tracked files, then new files.
pub fn writeStatus(w: *Io.Writer, changes: []const Change) !void {
    for (changes) |c| switch (c.kind) {
        .modified => try w.print(" M {s}\n", .{c.new.?.path}),
        .deleted => try w.print(" D {s}\n", .{c.old.?.path}),
        .added => {},
    };
    for (changes) |c| if (c.kind == .added) try w.print("?? {s}\n", .{c.new.?.path});
}

// #region write-diff
/// `git diff` for the changed and deleted files (new files aren't tracked yet, so git leaves them out too).
pub fn writeDiff(io: Io, arena: Allocator, w: *Io.Writer, git_dir: Io.Dir, dir: Io.Dir, changes: []const Change) !void {
    for (changes) |c| {
        if (c.kind == .added) continue;
        const old = c.old.?;
        const before = try pack.readAny(io, arena, git_dir, old.id);
        try w.print("diff --git a/{s} b/{s}\n", .{ old.path, old.path });
        if (c.kind == .deleted) {
            try w.print("deleted file mode {s}\nindex {s}..0000000\n--- a/{s}\n+++ /dev/null\n", .{ old.mode.text(), object.hex(old.id)[0..7], old.path });
            try diff.writeUnified(w, arena, try .split(arena, before.content), try .split(arena, ""));
        } else {
            const after = try dir.readFileAlloc(io, old.path, arena, .limited(1 << 30));
            try w.print("index {s}..{s} {s}\n--- a/{s}\n+++ b/{s}\n", .{ object.hex(old.id)[0..7], object.hex(c.new.?.id)[0..7], old.mode.text(), old.path, old.path });
            try diff.writeUnified(w, arena, try .split(arena, before.content), try .split(arena, after));
        }
    }
}
// #endregion write-diff

// #region test-git
test "status and diff give git's output for the same changes" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, ".git/objects");
    var git_dir = try tmp.dir.openDir(io, ".git", .{});
    defer git_dir.close(io);
    var numbers: Io.Writer.Allocating = .init(arena);
    for (1..21) |n| try numbers.writer.print("line {d}\n", .{n});
    try tmp.dir.writeFile(io, .{ .sub_path = "README.md", .data = "# Tour\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "numbers.txt", .data = numbers.written() });
    try tmp.dir.writeFile(io, .{ .sub_path = "list.txt", .data = "keep\ndrop me\nkeep too\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "old.txt", .data = "gone\n" });
    const head = (try tree.writeTree(io, gpa, git_dir, tmp.dir)).?;
    // The changes `git diff` was shown:
    try tmp.dir.writeFile(io, .{ .sub_path = "README.md", .data = "# Tour\nA cycling race.\n" });
    const changed = try std.mem.replaceOwned(u8, arena, numbers.written(), "line 3\n", "line three\n");
    try tmp.dir.writeFile(io, .{ .sub_path = "numbers.txt", .data = try std.mem.replaceOwned(u8, arena, changed, "line 18\n", "line eighteen\n") });
    try tmp.dir.writeFile(io, .{ .sub_path = "list.txt", .data = "keep\nkeep too\nnew last" });
    try tmp.dir.deleteFile(io, "old.txt");
    try tmp.dir.writeFile(io, .{ .sub_path = "new.txt", .data = "hi\n" });

    var old: std.ArrayList(File) = .empty;
    try committed(io, arena, git_dir, head, "", &old);
    var new: std.ArrayList(File) = .empty;
    try working(io, arena, tmp.dir, "", &new);
    const changes = try compare(arena, old.items, new.items);
    var out: Io.Writer.Allocating = .init(arena);
    try writeStatus(&out.writer, changes);
    try std.testing.expectEqualStrings(" M README.md\n M list.txt\n M numbers.txt\n D old.txt\n?? new.txt\n", out.written());
    out.clearRetainingCapacity();
    try writeDiff(io, arena, &out.writer, git_dir, tmp.dir, changes);
    // `git diff`'s output, for the same changes, pasted:
    try std.testing.expectEqualStrings(
        \\diff --git a/README.md b/README.md
        \\index 3457e8a..628e4ff 100644
        \\--- a/README.md
        \\+++ b/README.md
        \\@@ -1 +1,2 @@
        \\ # Tour
        \\+A cycling race.
        \\diff --git a/list.txt b/list.txt
        \\index 1bf3f67..5e1b1d6 100644
        \\--- a/list.txt
        \\+++ b/list.txt
        \\@@ -1,3 +1,3 @@
        \\ keep
        \\-drop me
        \\ keep too
        \\+new last
        \\\ No newline at end of file
        \\diff --git a/numbers.txt b/numbers.txt
        \\index c4352f8..31086c6 100644
        \\--- a/numbers.txt
        \\+++ b/numbers.txt
        \\@@ -1,6 +1,6 @@
        \\ line 1
        \\ line 2
        \\-line 3
        \\+line three
        \\ line 4
        \\ line 5
        \\ line 6
        \\@@ -15,6 +15,6 @@ line 14
        \\ line 15
        \\ line 16
        \\ line 17
        \\-line 18
        \\+line eighteen
        \\ line 19
        \\ line 20
        \\diff --git a/old.txt b/old.txt
        \\deleted file mode 100644
        \\index 286c5f5..0000000
        \\--- a/old.txt
        \\+++ /dev/null
        \\@@ -1 +0,0 @@
        \\-gone
        \\
    , out.written());
}
// #endregion test-git
