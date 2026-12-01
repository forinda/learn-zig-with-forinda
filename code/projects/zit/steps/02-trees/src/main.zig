//! zit: a version control tool that keeps its history the way git does, in a .git folder git can read.
//!
//!     zit init
//!     zit hash-object -w notes.txt
//!     zit cat-file -p c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791

const std = @import("std");
const object = @import("object.zig");
const tree = @import("tree.zig");

const usage =
    \\usage: zit init
    \\       zit hash-object [-w] <file>
    \\       zit cat-file -p|-t <id>
    \\       zit write-tree
    \\       zit ls-tree <id>
    \\
;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const cwd = std.Io.Dir.cwd();
    if (args.len < 2) return out.writeAll(usage);

    // #region commands
    if (std.mem.eql(u8, args[1], "init")) {
        try initRepo(io, cwd);
        try out.writeAll("Initialized an empty repository in .git\n");
    } else if (std.mem.eql(u8, args[1], "hash-object") and args.len >= 3) {
        const store = std.mem.eql(u8, args[2], "-w");
        const file = args[if (store) 3 else 2];
        const content = try cwd.readFileAlloc(io, file, gpa, .limited(1 << 30));
        defer gpa.free(content);
        const id = if (store) try object.write(io, gpa, try gitDir(io, cwd), .blob, content) else object.hash(.blob, content);
        try out.print("{s}\n", .{&object.hex(id)});
    } else if (std.mem.eql(u8, args[1], "cat-file") and args.len == 4) {
        const o = try object.read(io, gpa, try gitDir(io, cwd), try object.parseHex(args[3]));
        defer gpa.free(o.content);
        if (std.mem.eql(u8, args[2], "-t")) try out.print("{s}\n", .{@tagName(o.kind)}) else try out.writeAll(o.content);
    } else if (std.mem.eql(u8, args[1], "write-tree")) {
        var dir = try cwd.openDir(io, ".", .{ .iterate = true });
        defer dir.close(io);
        const id = try tree.writeTree(io, gpa, try gitDir(io, cwd), dir) orelse return out.writeAll("nothing to store: no files\n");
        try out.print("{s}\n", .{&object.hex(id)});
    } else if (std.mem.eql(u8, args[1], "ls-tree") and args.len == 3) {
        try lsTree(io, gpa, out, try gitDir(io, cwd), try object.parseHex(args[2]));
    } else try out.writeAll(usage);
    // #endregion commands
}

// #region ls-tree
/// A tree's entries as `git ls-tree` prints them: the mode (six digits), the kind, the id, a tab, the name.
fn lsTree(io: std.Io, gpa: std.mem.Allocator, out: *std.Io.Writer, git_dir: std.Io.Dir, id: object.Id) !void {
    const o = try object.read(io, gpa, git_dir, id);
    defer gpa.free(o.content);
    if (o.kind != .tree) return error.NotATree;
    const entries = try tree.decode(gpa, o.content);
    defer gpa.free(entries);
    for (entries) |e| {
        const kind = if (e.mode == .tree) "tree" else "blob";
        try out.print("{s:0>6} {s} {s}\t{s}\n", .{ e.mode.text(), kind, &object.hex(e.id), e.name });
    }
}
// #endregion ls-tree

// #region init
/// The folders and files git expects in a new repository: objects, refs/heads, and HEAD naming the branch `main`.
fn initRepo(io: std.Io, dir: std.Io.Dir) !void {
    try dir.createDirPath(io, ".git/objects");
    try dir.createDirPath(io, ".git/refs/heads");
    try dir.writeFile(io, .{ .sub_path = ".git/HEAD", .data = "ref: refs/heads/main\n" });
}
// #endregion init

fn gitDir(io: std.Io, cwd: std.Io.Dir) !std.Io.Dir {
    return cwd.openDir(io, ".git", .{}) catch error.NotARepository;
}

test {
    _ = object;
    _ = tree;
}
