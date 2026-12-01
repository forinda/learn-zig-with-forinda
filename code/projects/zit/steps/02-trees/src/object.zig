//! Objects: everything git stores is an object, named by the SHA-1 hash of its contents. Store the same bytes twice and
//! they get the same name, once. Objects are kept zlib-compressed in .git/objects/ab/cdef..., exactly as git keeps
//! them, so git can read what zit writes and the other way round.

const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const flate = std.compress.flate;

// #region id
/// An object's name: the 20-byte SHA-1 of its header and contents. Shown as 40 hex digits.
pub const Id = [20]u8;

pub fn hex(id: Id) [40]u8 {
    return std.fmt.bytesToHex(id, .lower);
}

pub fn parseHex(text: []const u8) !Id {
    if (text.len != 40) return error.BadId;
    var id: Id = undefined;
    _ = std.fmt.hexToBytes(&id, text) catch return error.BadId;
    return id;
}
// #endregion id

pub const Kind = enum { blob, tree, commit, tag };

// #region hash
/// The id an object would have: SHA-1 over a header ("blob 10", a zero byte) and then the contents. The header is
/// why a file and a tree with the same bytes get different ids.
pub fn hash(kind: Kind, content: []const u8) Id {
    var sha: std.crypto.hash.Sha1 = .init(.{});
    var header: [32]u8 = undefined;
    sha.update(std.fmt.bufPrint(&header, "{s} {d}\x00", .{ @tagName(kind), content.len }) catch unreachable);
    sha.update(content);
    var id: Id = undefined;
    sha.final(&id);
    return id;
}
// #endregion hash

/// The object's file: objects/ab/cdef... (the first two hex digits are a folder, so no folder holds too many).
fn path(buffer: []u8, id: Id) []const u8 {
    const h = hex(id);
    return std.fmt.bufPrint(buffer, "objects/{s}/{s}", .{ h[0..2], h[2..] }) catch unreachable;
}

// #region write
/// Stores an object in `git_dir` (the .git folder) and returns its id. An object that's already there is left alone:
/// same id, same bytes.
pub fn write(io: Io, gpa: Allocator, git_dir: Io.Dir, kind: Kind, content: []const u8) !Id {
    const id = hash(kind, content);
    var name: [64]u8 = undefined;
    const file_path = path(&name, id);
    if (git_dir.access(io, file_path, .{})) return id else |_| {}

    var compressed: Io.Writer.Allocating = try .initCapacity(gpa, 64 + content.len / 2);
    defer compressed.deinit();
    const window = try gpa.alloc(u8, flate.max_window_len);
    defer gpa.free(window);
    const z = try gpa.create(flate.Compress); // its tables are large: on the heap, not the stack
    defer gpa.destroy(z);
    z.* = try .init(&compressed.writer, window, .zlib, .default);
    try z.writer.print("{s} {d}\x00", .{ @tagName(kind), content.len });
    try z.writer.writeAll(content);
    try z.finish();

    try git_dir.createDirPath(io, file_path[0..10]); // objects/ab
    try git_dir.writeFile(io, .{ .sub_path = file_path, .data = compressed.written() });
    return id;
}
// #endregion write

pub const Object = struct {
    kind: Kind,
    content: []u8,
};

// #region read
/// Reads an object back: decompress, check the header, check the id. The content is the caller's to free.
pub fn read(io: Io, gpa: Allocator, git_dir: Io.Dir, id: Id) !Object {
    var name: [64]u8 = undefined;
    const file = git_dir.openFile(io, path(&name, id), .{}) catch |err| return if (err == error.FileNotFound) error.NoSuchObject else err;
    defer file.close(io);
    var file_buffer: [4096]u8 = undefined;
    var file_reader = file.reader(io, &file_buffer);
    const window = try gpa.alloc(u8, flate.max_window_len);
    defer gpa.free(window);
    var z: flate.Decompress = .init(&file_reader.interface, .zlib, window);
    const raw = try z.reader.allocRemaining(gpa, .limited(1 << 30));
    defer gpa.free(raw);
    const object = try parse(gpa, raw);
    errdefer gpa.free(object.content);
    if (!std.mem.eql(u8, &hash(object.kind, object.content), &id)) return error.Corrupt; // the name must match
    return object;
}
// #endregion read

/// "blob 10\x00hello zit\n" into its kind and a copy of its content.
fn parse(gpa: Allocator, raw: []const u8) !Object {
    const space = std.mem.indexOfScalar(u8, raw, ' ') orelse return error.Corrupt;
    const zero = std.mem.indexOfScalarPos(u8, raw, space, 0) orelse return error.Corrupt;
    const kind = std.meta.stringToEnum(Kind, raw[0..space]) orelse return error.Corrupt;
    const len = std.fmt.parseInt(usize, raw[space + 1 .. zero], 10) catch return error.Corrupt;
    if (len != raw.len - zero - 1) return error.Corrupt;
    return .{ .kind = kind, .content = try gpa.dupe(u8, raw[zero + 1 ..]) };
}

test "the id of a blob is git's: `printf 'hello zit\\n' | git hash-object --stdin`" {
    try std.testing.expectEqualStrings("c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791", &hex(hash(.blob, "hello zit\n")));
    try std.testing.expectEqualStrings("e69de29bb2d1d6434b8b29ae775ad8c2e48c5391", &hex(hash(.blob, ""))); // git's empty blob
}

test "written, then read back: the same kind and bytes, and the same id written twice is one file" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const id = try write(io, gpa, tmp.dir, .blob, "hello zit\n");
    try std.testing.expectEqual(id, try write(io, gpa, tmp.dir, .blob, "hello zit\n"));
    const object = try read(io, gpa, tmp.dir, id);
    defer gpa.free(object.content);
    try std.testing.expectEqual(Kind.blob, object.kind);
    try std.testing.expectEqualStrings("hello zit\n", object.content);
    try std.testing.expectError(error.NoSuchObject, read(io, gpa, tmp.dir, hash(.blob, "not stored")));
}

test "a damaged object is refused, not returned" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const id = try write(io, gpa, tmp.dir, .blob, "hello zit\n");
    var name: [64]u8 = undefined;
    const p = path(&name, id);
    const bytes = try tmp.dir.readFileAlloc(io, p, gpa, .unlimited);
    defer gpa.free(bytes);
    bytes[bytes.len - 6] ^= 0x10; // inside the compressed data
    try tmp.dir.writeFile(io, .{ .sub_path = p, .data = bytes });
    if (read(io, gpa, tmp.dir, id)) |object| {
        gpa.free(object.content);
        return error.TestExpectedError;
    } else |_| {}
}
