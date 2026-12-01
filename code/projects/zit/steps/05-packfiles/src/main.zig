//! zit: a version control tool that keeps its history the way git does, in a .git folder git can read.
//!
//!     zit init
//!     zit hash-object -w notes.txt
//!     zit commit -m "First commit"
//!     zit log

const std = @import("std");
const object = @import("object.zig");
const pack = @import("pack.zig");
const tree = @import("tree.zig");
const commit = @import("commit.zig");
const refs = @import("refs.zig");
const worktree = @import("worktree.zig");

const usage =
    \\usage: zit init
    \\       zit hash-object [-w] <file>
    \\       zit cat-file -p|-t <id>
    \\       zit write-tree
    \\       zit ls-tree <id>
    \\       zit commit -m <message>
    \\       zit log
    \\       zit status
    \\       zit diff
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
        const o = try pack.readAny(io, gpa, try gitDir(io, cwd), try object.parseHex(args[3]));
        defer gpa.free(o.content);
        if (std.mem.eql(u8, args[2], "-t")) try out.print("{s}\n", .{@tagName(o.kind)}) else try out.writeAll(o.content);
    } else if (std.mem.eql(u8, args[1], "write-tree")) {
        var dir = try cwd.openDir(io, ".", .{ .iterate = true });
        defer dir.close(io);
        const id = try tree.writeTree(io, gpa, try gitDir(io, cwd), dir) orelse return out.writeAll("nothing to store: no files\n");
        try out.print("{s}\n", .{&object.hex(id)});
    } else if (std.mem.eql(u8, args[1], "ls-tree") and args.len == 3) {
        try lsTree(io, gpa, out, try gitDir(io, cwd), try object.parseHex(args[2]));
    } else if (std.mem.eql(u8, args[1], "commit") and args.len == 4 and std.mem.eql(u8, args[2], "-m")) {
        try commitAll(io, gpa, out, init.environ_map, cwd, args[3]);
    } else if (std.mem.eql(u8, args[1], "log")) {
        const git_dir = try gitDir(io, cwd);
        var head_buffer: [256]u8 = undefined;
        const head = try refs.read(io, git_dir, try refs.headBranch(io, git_dir, &head_buffer)) orelse return out.writeAll("no commits yet\n");
        try commit.log(io, gpa, git_dir, out, head);
    } else if (std.mem.eql(u8, args[1], "status") or std.mem.eql(u8, args[1], "diff")) {
        try statusOrDiff(io, gpa, out, cwd, std.mem.eql(u8, args[1], "diff"));
    } else try out.writeAll(usage);
    // #endregion commands
}

// #region commit-all
/// Every file in the folder, as a new commit on the current branch: a tree, a commit naming it and the branch's last
/// commit, and the branch moved to it.
fn commitAll(io: std.Io, gpa: std.mem.Allocator, out: *std.Io.Writer, env: *std.process.Environ.Map, cwd: std.Io.Dir, message: []const u8) !void {
    const git_dir = try gitDir(io, cwd);
    var dir = try cwd.openDir(io, ".", .{ .iterate = true });
    defer dir.close(io);
    const tree_id = try tree.writeTree(io, gpa, git_dir, dir) orelse return out.writeAll("nothing to commit: no files\n");
    var buffer: [256]u8 = undefined;
    const branch = try refs.headBranch(io, git_dir, &buffer);
    const parent = try refs.read(io, git_dir, branch);
    const me: commit.Ident = .{
        .name = env.get("GIT_AUTHOR_NAME") orelse "zit",
        .email = env.get("GIT_AUTHOR_EMAIL") orelse "zit@localhost",
        .time = @intCast(std.Io.Timestamp.now(io, .real).toSeconds()),
    };
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try commit.encode(&bytes.writer, .{ .tree = tree_id, .parent = parent, .author = me, .committer = me, .message = message });
    const id = try object.write(io, gpa, git_dir, .commit, bytes.written());
    try refs.update(io, git_dir, branch, id);
    try out.print("[{s} {s}] {s}\n", .{ std.fs.path.basename(branch), object.hex(id)[0..7], message });
}
// #endregion commit-all

/// The working folder against the branch's last commit: `zit status` lists what changed, `zit diff` shows how.
fn statusOrDiff(io: std.Io, gpa: std.mem.Allocator, out: *std.Io.Writer, cwd: std.Io.Dir, show_diff: bool) !void {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const git_dir = try gitDir(io, cwd);
    var buffer: [256]u8 = undefined;
    var old: std.ArrayList(worktree.File) = .empty;
    if (try refs.read(io, git_dir, try refs.headBranch(io, git_dir, &buffer))) |head| {
        const c = try pack.readAny(io, arena, git_dir, head);
        try worktree.committed(io, arena, git_dir, (try commit.decode(c.content)).tree, "", &old);
    }
    var dir = try cwd.openDir(io, ".", .{ .iterate = true });
    defer dir.close(io);
    var new: std.ArrayList(worktree.File) = .empty;
    try worktree.working(io, arena, dir, "", &new);
    const changes = try worktree.compare(arena, old.items, new.items);
    if (show_diff) try worktree.writeDiff(io, arena, out, git_dir, dir, changes) else try worktree.writeStatus(out, changes);
}

// #region ls-tree
/// A tree's entries as `git ls-tree` prints them: the mode (six digits), the kind, the id, a tab, the name.
fn lsTree(io: std.Io, gpa: std.mem.Allocator, out: *std.Io.Writer, git_dir: std.Io.Dir, id: object.Id) !void {
    const o = try pack.readAny(io, gpa, git_dir, id);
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
    _ = commit;
    _ = refs;
    _ = worktree;
    _ = @import("diff.zig");
    _ = pack;
}

test "the log of git's packed repository: commits from the pack, the branch from packed-refs" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var git_dir = try std.Io.Dir.cwd().openDir(io, "testdata/stages.git", .{});
    defer git_dir.close(io);
    var buffer: [256]u8 = undefined;
    const head = (try refs.read(io, git_dir, try refs.headBranch(io, git_dir, &buffer))).?;
    try std.testing.expectEqualStrings("d84afedb017a8a02e95c2680d1bcd459ada4e1e6", &object.hex(head));
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try commit.log(io, gpa, git_dir, &out.writer, head);
    try std.testing.expectEqual(@as(usize, 6), std.mem.count(u8, out.written(), "\ncommit ") + 1);
    try std.testing.expect(std.mem.endsWith(u8, out.written(), "    Stage 1\n"));
}
