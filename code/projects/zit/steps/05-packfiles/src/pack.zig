//! Packfiles: when a repository is packed (`git gc`, or anything fetched from a server), its objects leave
//! .git/objects/ab/... and go into one file, .git/objects/pack/pack-*.pack, with an index beside it (.idx) saying
//! where each one is. Many are stored as deltas: "take that other object, copy these bytes, add these".

const std = @import("std");
const object = @import("object.zig");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const flate = std.compress.flate;

// #region index
/// An .idx file (version 2), read whole: it's small. After a header, a table of 256 counts (how many ids start with
/// a byte up to each value), then every id sorted, their checksums, and where each object starts in the pack.
pub const Index = struct {
    bytes: []const u8,
    count: u32,

    pub fn init(bytes: []const u8) !Index {
        if (bytes.len < 8 + 256 * 4 or !std.mem.eql(u8, bytes[0..4], "\xfftOc") or readU32(bytes, 4) != 2) return error.BadIndex;
        const count = readU32(bytes, 8 + 255 * 4); // the last count: all of them
        if (bytes.len < 8 + 256 * 4 + count * (20 + 4 + 4)) return error.BadIndex;
        return .{ .bytes = bytes, .count = count };
    }

    /// Where `id` starts in the pack, or null if this pack doesn't have it. The count table narrows the search to
    /// the ids that start with the same byte; a binary search finds it among those.
    pub fn find(ix: Index, wanted: object.Id) ?u64 {
        var lo: u32 = if (wanted[0] == 0) 0 else readU32(ix.bytes, 8 + (@as(usize, wanted[0]) - 1) * 4);
        var hi: u32 = readU32(ix.bytes, 8 + @as(usize, wanted[0]) * 4);
        const ids = ix.bytes[8 + 256 * 4 ..];
        while (lo < hi) {
            const mid = lo + (hi - lo) / 2;
            switch (std.mem.order(u8, ids[mid * 20 ..][0..20], &wanted)) {
                .lt => lo = mid + 1,
                .gt => hi = mid,
                .eq => return ix.offset(mid),
            }
        }
        return null;
    }

    pub fn id(ix: Index, i: u32) object.Id {
        return ix.bytes[8 + 256 * 4 + i * 20 ..][0..20].*;
    }

    /// Offsets are 4 bytes; one with its top bit set is instead an index into a table of 8-byte offsets, for packs
    /// over 2 GB.
    fn offset(ix: Index, i: u32) u64 {
        const offsets = 8 + 256 * 4 + ix.count * 24;
        const small = readU32(ix.bytes, offsets + i * 4);
        if (small & 0x8000_0000 == 0) return small;
        const large = offsets + ix.count * 4 + (small & 0x7fff_ffff) * 8;
        return std.mem.readInt(u64, ix.bytes[large..][0..8], .big);
    }
};
// #endregion index

fn readU32(bytes: []const u8, at: usize) u32 {
    return std.mem.readInt(u32, bytes[at..][0..4], .big); // packs use big-endian, unlike the key-value log
}

// #region pack
pub const Pack = struct {
    io: Io,
    file: Io.File,
    index: Index,
    git_dir: Io.Dir, // for a delta whose base is outside the pack

    /// The object at `offset`: its header says its kind and size, then zlib-compressed data. A delta is applied to
    /// its base, which may itself be a delta: a chain, followed to its end.
    pub fn read(p: *const Pack, gpa: Allocator, at: u64) error{ Corrupt, OutOfMemory, ReadFailed, NoSuchObject }!object.Object {
        var buffer: [4096]u8 = undefined;
        var reader = p.file.reader(p.io, &buffer);
        reader.seekTo(at) catch return error.ReadFailed;
        const in = &reader.interface;
        // A byte: a continue bit, three bits of type, four bits of size; more size in 7-bit groups after it.
        var byte = in.takeByte() catch return error.Corrupt;
        const kind: u3 = @truncate(byte >> 4);
        var size: u64 = byte & 0x0f;
        var shift: u6 = 4;
        while (byte & 0x80 != 0) : (shift += 7) {
            byte = in.takeByte() catch return error.Corrupt;
            if (shift > 57) return error.Corrupt;
            size |= @as(u64, byte & 0x7f) << shift;
        }
        switch (kind) {
            // the pack's own numbering: 1 commit, 2 tree, 3 blob, 4 tag
            1, 2, 3, 4 => return .{ .kind = ([_]object.Kind{ .commit, .tree, .blob, .tag })[kind - 1], .content = try inflate(gpa, in, size) },
            6 => { // a delta against the object a distance back in this pack
                const base_at = at - (try distance(in));
                const delta = try inflate(gpa, in, size);
                defer gpa.free(delta);
                const base = try p.read(gpa, base_at);
                defer gpa.free(base.content);
                return .{ .kind = base.kind, .content = try apply(gpa, base.content, delta) };
            },
            7 => { // a delta against an object named by id
                const base_id = (in.takeArray(20) catch return error.Corrupt).*;
                const delta = try inflate(gpa, in, size);
                defer gpa.free(delta);
                const base = try readAny(p.io, gpa, p.git_dir, base_id);
                defer gpa.free(base.content);
                return .{ .kind = base.kind, .content = try apply(gpa, base.content, delta) };
            },
            else => return error.Corrupt,
        }
    }
};
// #endregion pack

/// zlib data of a known size, decompressed.
fn inflate(gpa: Allocator, in: *Io.Reader, size: u64) ![]u8 {
    if (size > 1 << 30) return error.Corrupt;
    const window = try gpa.alloc(u8, flate.max_window_len);
    defer gpa.free(window);
    var z: flate.Decompress = .init(in, .zlib, window);
    const out = try gpa.alloc(u8, @intCast(size));
    errdefer gpa.free(out);
    z.reader.readSliceAll(out) catch return error.Corrupt;
    return out;
}

/// An offset delta's distance back: 7 bits a byte, big-endian, and 1 added at each step so no two encodings mean the
/// same number (git's own twist on a varint).
fn distance(in: *Io.Reader) !u64 {
    var byte = in.takeByte() catch return error.Corrupt;
    var d: u64 = byte & 0x7f;
    while (byte & 0x80 != 0) {
        byte = in.takeByte() catch return error.Corrupt;
        if (d > std.math.maxInt(u64) >> 8) return error.Corrupt;
        d = ((d + 1) << 7) | (byte & 0x7f);
    }
    return d;
}

// #region apply
/// A delta: the base's size and the result's size, then instructions. A byte with its top bit set is "copy": its low
/// 7 bits say which offset and size bytes follow, and that many bytes are copied from the base. Otherwise it's
/// "insert": the byte is a count, and that many new bytes follow.
fn apply(gpa: Allocator, base: []const u8, delta: []const u8) ![]u8 {
    var i: usize = 0;
    if (try varint(delta, &i) != base.len) return error.Corrupt;
    const out = try gpa.alloc(u8, try varint(delta, &i));
    errdefer gpa.free(out);
    var o: usize = 0;
    while (i < delta.len) {
        const op = delta[i];
        i += 1;
        if (op & 0x80 != 0) {
            var from: usize = 0;
            var len: usize = 0;
            for (0..4) |b| if (op & (@as(u8, 1) << @intCast(b)) != 0) {
                if (i >= delta.len) return error.Corrupt;
                from |= @as(usize, delta[i]) << @intCast(8 * b);
                i += 1;
            };
            for (0..3) |b| if (op & (@as(u8, 0x10) << @intCast(b)) != 0) {
                if (i >= delta.len) return error.Corrupt;
                len |= @as(usize, delta[i]) << @intCast(8 * b);
                i += 1;
            };
            if (len == 0) len = 0x10000;
            if (from + len > base.len or o + len > out.len) return error.Corrupt;
            @memcpy(out[o..][0..len], base[from..][0..len]);
            o += len;
        } else {
            if (op == 0 or i + op > delta.len or o + op > out.len) return error.Corrupt;
            @memcpy(out[o..][0..op], delta[i..][0..op]);
            o += op;
            i += op;
        }
    }
    if (o != out.len) return error.Corrupt;
    return out;
}
// #endregion apply

/// The sizes at a delta's start: 7 bits a byte, little-endian (unlike `distance`).
fn varint(bytes: []const u8, i: *usize) !usize {
    var value: usize = 0;
    var shift: u6 = 0;
    while (true) : (shift += 7) {
        if (i.* >= bytes.len or shift > 56) return error.Corrupt;
        const byte = bytes[i.*];
        i.* += 1;
        value |= @as(usize, byte & 0x7f) << shift;
        if (byte & 0x80 == 0) return value;
    }
}

// #region read-any
/// An object, wherever it is: loose first, then each pack in objects/pack. Checked against its id either way.
pub fn readAny(io: Io, gpa: Allocator, git_dir: Io.Dir, id: object.Id) error{ Corrupt, OutOfMemory, ReadFailed, NoSuchObject }!object.Object {
    if (object.read(io, gpa, git_dir, id)) |o| return o else |err| if (err != error.NoSuchObject) return error.ReadFailed;
    var packs = git_dir.openDir(io, "objects/pack", .{ .iterate = true }) catch return error.NoSuchObject;
    defer packs.close(io);
    var it = packs.iterate();
    while (it.next(io) catch return error.ReadFailed) |e| {
        if (!std.mem.endsWith(u8, e.name, ".idx")) continue;
        const idx_bytes = packs.readFileAlloc(io, e.name, gpa, .limited(1 << 30)) catch return error.ReadFailed;
        defer gpa.free(idx_bytes);
        const index = Index.init(idx_bytes) catch return error.Corrupt;
        const at = index.find(id) orelse continue;
        var name: [256]u8 = undefined;
        const pack_name = std.fmt.bufPrint(&name, "{s}.pack", .{e.name[0 .. e.name.len - 4]}) catch return error.Corrupt;
        const file = packs.openFile(io, pack_name, .{}) catch return error.ReadFailed;
        defer file.close(io);
        const p: Pack = .{ .io = io, .file = file, .index = index, .git_dir = git_dir };
        const o = try p.read(gpa, at);
        if (!std.mem.eql(u8, &object.hash(o.kind, o.content), &id)) {
            gpa.free(o.content);
            return error.Corrupt;
        }
        return o;
    }
    return error.NoSuchObject;
}
// #endregion read-any

fn fixture(io: Io) !Io.Dir {
    return Io.Dir.cwd().openDir(io, "testdata/stages.git", .{}); // zig build test runs in the project's folder
}

// #region test-all
test "every object in git's pack reads back, deltas and chains of deltas included, and matches its id" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    var git_dir = try fixture(io);
    defer git_dir.close(io);
    var packs = try git_dir.openDir(io, "objects/pack", .{ .iterate = true });
    defer packs.close(io);
    var it = packs.iterate();
    var objects: u32 = 0;
    while (try it.next(io)) |e| if (std.mem.endsWith(u8, e.name, ".idx")) {
        const bytes = try packs.readFileAlloc(io, e.name, gpa, .unlimited);
        defer gpa.free(bytes);
        const index = try Index.init(bytes);
        for (0..index.count) |i| {
            const o = try readAny(io, gpa, git_dir, index.id(@intCast(i))); // readAny checks the id
            gpa.free(o.content);
            objects += 1;
        }
    };
    try std.testing.expectEqual(@as(u32, 24), objects); // git verify-pack: 19 whole, 5 deltas
}
// #endregion test-all

test "a delta, applied: copy from the base, insert new bytes" {
    const gpa = std.testing.allocator;
    // base "hello world" (11), result "hello zit world" (15): copy 6 from 0, insert "zit ", copy 5 from 6
    const delta = [_]u8{ 11, 15, 0x90, 6, 4, 'z', 'i', 't', ' ', 0x91, 6, 5 };
    const out = try apply(gpa, "hello world", &delta);
    defer gpa.free(out);
    try std.testing.expectEqualStrings("hello zit world", out);
    try std.testing.expectError(error.Corrupt, apply(gpa, "hello", &delta)); // the wrong base
}
