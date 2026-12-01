//! Trees: a folder, as an object. Each entry is a mode, a name and the id of what it names (a blob for a file, another
//! tree for a folder). Change one file and its blob's id changes, so its tree's bytes change, so that tree's id, all
//! the way up: a whole folder's id says everything in it. That's a Merkle tree.

const std = @import("std");
const object = @import("object.zig");
const Io = std.Io;
const Allocator = std.mem.Allocator;

// #region entry
pub const Mode = enum {
    file,
    executable,
    tree,

    /// As git writes it: octal, and 40000 for a tree (no leading zero).
    pub fn text(m: Mode) []const u8 {
        return switch (m) {
            .file => "100644",
            .executable => "100755",
            .tree => "40000",
        };
    }
};

pub const Entry = struct { mode: Mode, name: []const u8, id: object.Id };
// #endregion entry

// #region order
/// git's order for a tree's entries: by name, bytewise, except that a folder compares as if its name ended in "/".
/// So `a.txt` comes before the folder `a` ("a." < "a/"), and the same tree always gets the same bytes and id.
fn lessThan(_: void, a: Entry, b: Entry) bool {
    var ka: [256]u8 = undefined;
    var kb: [256]u8 = undefined;
    return std.mem.lessThan(u8, sortKey(&ka, a), sortKey(&kb, b));
}

fn sortKey(buffer: *[256]u8, e: Entry) []const u8 {
    @memcpy(buffer[0..e.name.len], e.name);
    if (e.mode != .tree) return buffer[0..e.name.len];
    buffer[e.name.len] = '/';
    return buffer[0 .. e.name.len + 1];
}
// #endregion order

// #region encode
/// The tree's bytes: for each entry, "<mode> <name>", a zero byte, then the id as 20 raw bytes (not hex).
pub fn encode(gpa: Allocator, entries: []Entry) ![]u8 {
    std.mem.sort(Entry, entries, {}, lessThan);
    var out: Io.Writer.Allocating = .init(gpa);
    errdefer out.deinit();
    for (entries) |e| {
        try out.writer.print("{s} {s}\x00", .{ e.mode.text(), e.name });
        try out.writer.writeAll(&e.id);
    }
    return out.toOwnedSlice();
}
// #endregion encode

/// A tree's bytes back into entries; the names point into `content`.
pub fn decode(gpa: Allocator, content: []const u8) ![]Entry {
    var entries: std.ArrayList(Entry) = .empty;
    errdefer entries.deinit(gpa);
    var rest = content;
    while (rest.len > 0) {
        const space = std.mem.indexOfScalar(u8, rest, ' ') orelse return error.Corrupt;
        const zero = std.mem.indexOfScalarPos(u8, rest, space, 0) orelse return error.Corrupt;
        if (rest.len < zero + 21) return error.Corrupt;
        const mode: Mode = if (std.mem.eql(u8, rest[0..space], "40000")) .tree else if (std.mem.eql(u8, rest[0..space], "100755")) .executable else .file;
        try entries.append(gpa, .{ .mode = mode, .name = rest[space + 1 .. zero], .id = rest[zero + 1 ..][0..20].* });
        rest = rest[zero + 21 ..];
    }
    return entries.toOwnedSlice(gpa);
}

// #region write-tree
/// Stores a folder, everything in it, as objects, and returns the folder's tree id. `.git` is left out, and so are
/// empty folders (git tracks files; a folder exists only to hold some).
pub fn writeTree(io: Io, gpa: Allocator, git_dir: Io.Dir, dir: Io.Dir) !?object.Id {
    var arena: std.heap.ArenaAllocator = .init(gpa); // names, for this folder only
    defer arena.deinit();
    var entries: std.ArrayList(Entry) = .empty;
    var it = dir.iterate();
    while (try it.next(io)) |e| {
        if (std.mem.eql(u8, e.name, ".git")) continue;
        const name = try arena.allocator().dupe(u8, e.name);
        switch (e.kind) {
            .file => {
                const content = try dir.readFileAlloc(io, name, gpa, .limited(1 << 30));
                defer gpa.free(content);
                const id = try object.write(io, gpa, git_dir, .blob, content);
                try entries.append(arena.allocator(), .{ .mode = try fileMode(io, dir, name), .name = name, .id = id });
            },
            .directory => {
                var sub = try dir.openDir(io, name, .{ .iterate = true });
                defer sub.close(io);
                const id = try writeTree(io, gpa, git_dir, sub) orelse continue; // empty: not tracked
                try entries.append(arena.allocator(), .{ .mode = .tree, .name = name, .id = id });
            },
            else => {}, // symbolic links and the rest: not tracked by zit
        }
    }
    if (entries.items.len == 0) return null;
    const content = try encode(gpa, entries.items);
    defer gpa.free(content);
    return try object.write(io, gpa, git_dir, .tree, content);
}
// #endregion write-tree

/// A file is executable if its owner may run it (git keeps only that one bit). Windows has no such bit.
pub fn fileMode(io: Io, dir: Io.Dir, name: []const u8) !Mode {
    if (!Io.File.Permissions.has_executable_bit) return .file;
    const stat = try dir.statFile(io, name, .{});
    return if (stat.permissions.toMode() & 0o100 != 0) .executable else .file;
}

test "git's order: a file a.txt before a folder a, a folder a before a file a0" {
    const gpa = std.testing.allocator;
    const zero: object.Id = @splat(0);
    var entries = [_]Entry{
        .{ .mode = .file, .name = "a0", .id = zero },
        .{ .mode = .tree, .name = "a", .id = zero },
        .{ .mode = .file, .name = "a.txt", .id = zero },
    };
    const bytes = try encode(gpa, &entries);
    defer gpa.free(bytes);
    try std.testing.expectEqualStrings("a.txt", entries[0].name);
    try std.testing.expectEqualStrings("a", entries[1].name);
    try std.testing.expectEqualStrings("a0", entries[2].name);
    const back = try decode(gpa, bytes);
    defer gpa.free(back);
    try std.testing.expectEqual(@as(usize, 3), back.len);
    try std.testing.expectEqual(Mode.tree, back[1].mode);
}

// #region test-git
test "the same folder gives git's tree id (computed by `git add -A && git write-tree`)" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, ".git/objects");
    try tmp.dir.createDirPath(io, "src/empty");
    try tmp.dir.writeFile(io, .{ .sub_path = "README.md", .data = "# Tour\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "src/main.zig", .data = "pub fn main() void {}\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "src.txt", .data = "not the folder\n" });
    var git_dir = try tmp.dir.openDir(io, ".git", .{});
    defer git_dir.close(io);
    const id = (try writeTree(io, gpa, git_dir, tmp.dir)).?;
    try std.testing.expectEqualStrings("8c8621ac311743191cada6b7c5d89844a4176084", &object.hex(id));
}
// #endregion test-git
