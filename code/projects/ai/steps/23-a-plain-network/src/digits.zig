//! Pictures of handwritten digits, from the files of MNIST.

const std = @import("std");
const Allocator = std.mem.Allocator;

// #region pictures
/// Many pictures of the same size, one after another. Each pixel is a byte: 0 is empty, and 255 is full ink.
pub const Pictures = struct {
    high: usize,
    wide: usize,
    pixels: []const u8,
    /// Which digit each picture shows.
    answers: []const u8,

    pub fn one(pictures: Pictures, i: usize) []const u8 {
        const size = pictures.high * pictures.wide;
        return pictures.pixels[i * size ..][0..size];
    }
};
// #endregion pictures

// #region read
/// A file starts with two zeros, the kind of its numbers (8: bytes), and how many sizes follow. Then come the sizes.
fn sizes(comptime count: usize, file: []const u8) ![count]usize {
    const start = 4 + 4 * count;
    if (file.len < start or !std.mem.eql(u8, file[0..4], &.{ 0, 0, 8, count })) return error.NotIdx;
    var out: [count]usize = undefined;
    var all: usize = 1;
    for (&out, 0..) |*size, i| {
        size.* = std.mem.readInt(u32, file[4 + 4 * i ..][0..4], .big);
        all = try std.math.mul(usize, all, size.*);
    }
    if (file.len - start != all) return error.WrongLength; // half a download, for example
    return out;
}

/// The pictures of one file with the answers of another. Nothing is copied.
pub fn read(pictures: []const u8, answers: []const u8) !Pictures {
    const count, const high, const wide = try sizes(3, pictures);
    const others = try sizes(1, answers);
    if (count != others[0]) return error.DifferentCounts;
    for (answers[8..]) |answer| if (answer > 9) return error.NotADigit;
    return .{ .high = high, .wide = wide, .pixels = pictures[16..], .answers = answers[8..] };
}
// #endregion read

pub const help =
    \\The pictures aren't here yet. Make a folder "data" next to build.zig, and get these four files (11 MB):
    \\
    \\  mkdir data
    \\  cd data
    \\  curl -O https://storage.googleapis.com/cvdf-datasets/mnist/train-images-idx3-ubyte.gz
    \\  curl -O https://storage.googleapis.com/cvdf-datasets/mnist/train-labels-idx1-ubyte.gz
    \\  curl -O https://storage.googleapis.com/cvdf-datasets/mnist/t10k-images-idx3-ubyte.gz
    \\  curl -O https://storage.googleapis.com/cvdf-datasets/mnist/t10k-labels-idx1-ubyte.gz
    \\
;

// #region load
/// Reads a file from the folder `data`, and unpacks it.
fn unpack(io: std.Io, arena: Allocator, name: []const u8) ![]u8 {
    var folder = try std.Io.Dir.cwd().openDir(io, "data", .{});
    defer folder.close(io);
    const file = try folder.readFileAlloc(io, name, arena, .limited(20_000_000));
    var input: std.Io.Reader = .fixed(file);
    const window = try arena.alloc(u8, std.compress.flate.max_window_len);
    var gzip: std.compress.flate.Decompress = .init(&input, .gzip, window);
    return gzip.reader.allocRemaining(arena, .limited(50_000_000));
}

/// 60,000 pictures to learn from, or 10,000 others to judge with.
pub fn load(io: std.Io, arena: Allocator, part: enum { learn, judge }) !Pictures {
    const name = if (part == .learn) "train" else "t10k";
    const pictures = try std.fmt.allocPrint(arena, "{s}-images-idx3-ubyte.gz", .{name});
    const answers = try std.fmt.allocPrint(arena, "{s}-labels-idx1-ubyte.gz", .{name});
    return read(try unpack(io, arena, pictures), try unpack(io, arena, answers));
}
// #endregion load

// #region draw
/// Pictures side by side. A character is about twice as high as wide, so each one stands for two pixels, one above the other.
pub fn draw(out: *std.Io.Writer, wide: usize, pictures: []const []const u8) !void {
    const shades = " .:-=+*#%@";
    var row: usize = 0;
    while (row + 1 < pictures[0].len / wide) : (row += 2) {
        for (pictures) |picture| {
            for (picture[row * wide ..][0..wide], picture[(row + 1) * wide ..][0..wide]) |upper, lower| {
                try out.writeByte(shades[(@as(usize, upper) + lower) * shades.len / 511]);
            }
            try out.writeAll("  ");
        }
        try out.writeAll("\x1b[K\n"); // clears what's left of an earlier line
    }
}
// #endregion draw

// #region typical
/// For each digit, the average of all its pictures.
pub fn typical(arena: Allocator, pictures: Pictures) ![10][]f64 {
    const size = pictures.high * pictures.wide;
    var sums: [10][]f64 = undefined;
    var counts: [10]f64 = @splat(0);
    for (&sums) |*sum| {
        sum.* = try arena.alloc(f64, size);
        @memset(sum.*, 0);
    }
    for (pictures.answers, 0..) |answer, i| {
        counts[answer] += 1;
        for (sums[answer], pictures.one(i)) |*sum, pixel| sum.* += @floatFromInt(pixel);
    }
    for (sums, counts) |sum, count| for (sum) |*v| {
        v.* /= @max(1, count);
    };
    return sums;
}

/// Which of the averages is closest to this picture?
pub fn nearest(averages: [10][]const f64, picture: []const u8) usize {
    var best: usize = 0;
    var least = std.math.inf(f64);
    for (averages, 0..) |average, digit| {
        var far: f64 = 0;
        for (average, picture) |a, pixel| far += (a - @as(f64, @floatFromInt(pixel))) * (a - @as(f64, @floatFromInt(pixel)));
        if (far < least) {
            least = far;
            best = digit;
        }
    }
    return best;
}
// #endregion typical

// #region test
/// Two pictures with 2 x 3 pixels: a 7 and a 1. Written by hand, so that the tests need no download.
const two = [_]u8{ 0, 0, 8, 3, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 3 } ++ [_]u8{ 255, 255, 255, 0, 0, 255 } ++ [_]u8{ 0, 255, 0, 0, 255, 0 };
const names = [_]u8{ 0, 0, 8, 1, 0, 0, 0, 2, 7, 1 };

test "two small pictures" {
    const pictures = try read(&two, &names);
    try std.testing.expectEqual(2, pictures.high);
    try std.testing.expectEqual(3, pictures.wide);
    try std.testing.expectEqualSlices(u8, &.{ 7, 1 }, pictures.answers);
    try std.testing.expectEqualSlices(u8, &.{ 0, 255, 0, 0, 255, 0 }, pictures.one(1));
}

test "broken files are noticed" {
    try std.testing.expectError(error.WrongLength, read(two[0 .. two.len - 1], &names));
    try std.testing.expectError(error.NotIdx, read(&names, &names));
    try std.testing.expectError(error.NotIdx, read("<html>Not found", &names));
    try std.testing.expectError(error.DifferentCounts, read(&two, &.{ 0, 0, 8, 1, 0, 0, 0, 1, 7 }));
    try std.testing.expectError(error.NotADigit, read(&two, &.{ 0, 0, 8, 1, 0, 0, 0, 2, 7, 10 }));
}

test "each picture is closest to its own average" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const pictures = try read(&two, &names);
    const averages = try typical(arena.allocator(), pictures);
    try std.testing.expectEqual(7, nearest(averages, pictures.one(0)));
    try std.testing.expectEqual(1, nearest(averages, pictures.one(1)));
}

test "one line for two rows" {
    var buffer: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    const pictures = try read(&two, &names);
    try draw(&out, 3, &.{ pictures.one(0), pictures.one(1) });
    try std.testing.expectEqualStrings("==@   @   \x1b[K\n", out.buffered());
}
// #endregion test
