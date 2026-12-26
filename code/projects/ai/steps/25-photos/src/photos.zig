//! Small colour photos of ten kinds of things, from the files of CIFAR-10.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Pictures = @import("digits.zig").Pictures;

pub const names = [_][]const u8{ "plane", "car", "bird", "cat", "deer", "dog", "frog", "horse", "ship", "truck" };

pub const help =
    \\The photos aren't here yet. Get them into the folder "data" next to build.zig (170 MB):
    \\
    \\  mkdir data
    \\  cd data
    \\  curl -O https://www.cs.toronto.edu/~kriz/cifar-10-binary.tar.gz
    \\  tar xzf cifar-10-binary.tar.gz
    \\
;

// #region read
/// Photos from one or more files. Each has a byte for its answer, and then 1024 pixels in red, 1024 in green and 1024 in blue.
/// To the rest of the program that's a picture with 96 rows: the three colours, one below the other.
pub fn read(arena: Allocator, files: []const []const u8) !Pictures {
    var count: usize = 0;
    for (files) |file| {
        if (file.len == 0 or file.len % 3073 != 0) return error.WrongLength;
        count += file.len / 3073;
    }
    const pixels = try arena.alloc(u8, 3072 * count);
    const answers = try arena.alloc(u8, count);
    var i: usize = 0;
    for (files) |file| {
        var photos = std.mem.window(u8, file, 3073, 3073);
        while (photos.next()) |photo| : (i += 1) {
            if (photo[0] >= names.len) return error.UnknownAnswer;
            answers[i] = photo[0];
            @memcpy(pixels[3072 * i ..][0..3072], photo[1..]);
        }
    }
    return .{ .high = 96, .wide = 32, .pixels = pixels, .answers = answers };
}
// #endregion read

/// 50,000 photos to learn from, or 10,000 others.
pub fn load(io: std.Io, arena: Allocator, part: enum { learn, judge }) !Pictures {
    const all = [_][]const u8{ "data_batch_1.bin", "data_batch_2.bin", "data_batch_3.bin", "data_batch_4.bin", "data_batch_5.bin", "test_batch.bin" };
    const some = if (part == .learn) all[0..5] else all[5..];
    var folder = try std.Io.Dir.cwd().openDir(io, "data/cifar-10-batches-bin", .{});
    defer folder.close(io);
    var files: [5][]const u8 = undefined;
    for (some, files[0..some.len]) |name, *file| file.* = try folder.readFileAlloc(io, name, arena, .limited(40_000_000));
    return read(arena, files[0..some.len]);
}

// #region varied
/// The same photo as another one: turned over like in a mirror, or moved by a few pixels. At the edge, the last pixel repeats.
pub fn varied(comptime T: type, photo: *const [3072]T, turn: bool, right: isize, down: isize) [3072]T {
    var out: [3072]T = undefined;
    for (&out, 0..) |*value, i| {
        const place = i % 1024;
        const row = std.math.clamp(@as(isize, @intCast(place / 32)) - down, 0, 31);
        const column = std.math.clamp(@as(isize, @intCast(place % 32)) - right, 0, 31);
        value.* = photo[i - place + 32 * @as(usize, @intCast(row)) + @as(usize, @intCast(if (turn) 31 - column else column))];
    }
    return out;
}

/// A new one each time: half of them turned over, and moved by up to 3 pixels.
pub fn vary(random: std.Random, photo: *[3072]f64) void {
    photo.* = varied(f64, photo, random.boolean(), random.intRangeAtMost(isize, -3, 3), random.intRangeAtMost(isize, -3, 3));
}
// #endregion varied

// #region draw
/// Photos side by side, in colour. A half block shows two pixels: the upper one is its own colour, the lower one that behind it.
pub fn draw(out: *std.Io.Writer, photos: []const *const [3072]u8) !void {
    for (0..16) |line| {
        for (photos) |photo| {
            for (0..32) |column| {
                const upper = 64 * line + column;
                const lower = upper + 32;
                try out.print("\x1b[38;2;{d};{d};{d};48;2;{d};{d};{d}m▀", .{
                    photo[upper], photo[1024 + upper], photo[2048 + upper],
                    photo[lower], photo[1024 + lower], photo[2048 + lower],
                });
            }
            try out.writeAll("\x1b[0m  ");
        }
        try out.writeAll("\x1b[K\n");
    }
}
// #endregion draw

// #region test
test "a photo from its bytes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var file: [2 * 3073]u8 = @splat(0);
    file[0] = 8; // a ship
    file[1 + 32] = 200; // red, at the start of the second row
    file[3073] = 6; // a frog
    file[3073 + 1 + 1024] = 100; // green, in the first pixel
    const photos = try read(arena.allocator(), &.{&file});
    try std.testing.expectEqualStrings("ship", names[photos.answers[0]]);
    try std.testing.expectEqualStrings("frog", names[photos.answers[1]]);
    try std.testing.expectEqual(200, photos.one(0)[32]);
    try std.testing.expectEqual(100, photos.one(1)[1024]);
    try std.testing.expectError(error.WrongLength, read(arena.allocator(), &.{file[0..4000]}));
    file[0] = 10;
    try std.testing.expectError(error.UnknownAnswer, read(arena.allocator(), &.{&file}));
}

test "turned over twice, it's the same photo again" {
    var photo: [3072]u8 = undefined;
    for (&photo, 0..) |*v, i| v.* = @truncate(i * 7);
    const once = varied(u8, &photo, true, 0, 0);
    try std.testing.expectEqual(photo[0], once[31]);
    try std.testing.expectEqual(photo[1024 + 33], once[1024 + 62]); // each colour for itself
    try std.testing.expectEqualSlices(u8, &photo, &varied(u8, &once, true, 0, 0));
    try std.testing.expectEqual(photo[0], varied(u8, &photo, false, 2, 1)[34]);
}
// #endregion test
