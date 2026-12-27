//! Your own picture: read from a PPM file, and made as small as the photos the network knows.

const std = @import("std");
const Allocator = std.mem.Allocator;

// #region ppm
pub const Image = struct {
    wide: usize,
    high: usize,
    /// Red, green and blue of each pixel, row after row.
    pixels: []const u8,

    /// "P6", the width, the height and 255, with spaces or lines between them. Then one more byte, and the pixels.
    pub fn read(bytes: []const u8) !Image {
        if (!std.mem.startsWith(u8, bytes, "P6")) return error.NotAPpm;
        var at: usize = 2;
        const wide = try number(bytes, &at);
        const high = try number(bytes, &at);
        if (try number(bytes, &at) != 255) return error.NotAPpm;
        at += 1;
        if (wide == 0 or high == 0 or wide > 100_000 or high > 100_000) return error.NotAPpm;
        if (at > bytes.len or bytes.len - at < 3 * wide * high) return error.TooShort;
        return .{ .wide = wide, .high = high, .pixels = bytes[at..][0 .. 3 * wide * high] };
    }

    fn number(bytes: []const u8, at: *usize) !usize {
        while (at.* < bytes.len and (std.ascii.isWhitespace(bytes[at.*]) or bytes[at.*] == '#')) {
            // A comment goes to the end of its line.
            if (bytes[at.*] == '#') while (at.* < bytes.len and bytes[at.*] != '\n') : (at.* += 1) {};
            at.* += 1;
        }
        const from = @min(at.*, bytes.len);
        at.* = from;
        while (at.* < bytes.len and std.ascii.isDigit(bytes[at.*])) at.* += 1;
        return std.fmt.parseInt(usize, bytes[from..at.*], 10) catch error.NotAPpm;
    }

    /// The largest square in the middle, with 32 x 32 pixels. Each one is the average of all that it stands for.
    pub fn small(image: Image) [3072]u8 {
        const side = @min(image.wide, image.high);
        const top = (image.high - side) / 2;
        const left = (image.wide - side) / 2;
        var out: [3072]u8 = undefined;
        for (0..32) |row| for (0..32) |column| {
            var sums: [3]usize = @splat(0);
            const rows = piece(side, row);
            const columns = piece(side, column);
            for (rows[0]..rows[1]) |y| for (columns[0]..columns[1]) |x| {
                for (&sums, image.pixels[3 * ((top + y) * image.wide + left + x) ..][0..3]) |*sum, v| sum.* += v;
            };
            const count = (rows[1] - rows[0]) * (columns[1] - columns[0]);
            for (sums, 0..) |sum, colour| out[1024 * colour + 32 * row + column] = @intCast((sum + count / 2) / count);
        };
        return out;
    }

    /// From where to where the i-th of 32 pieces goes. It's always at least one pixel.
    fn piece(side: usize, i: usize) [2]usize {
        const from = i * side / 32;
        return .{ from, @max(from + 1, (i + 1) * side / 32) };
    }
};
// #endregion ppm

// #region test
test "a picture from its bytes, with a comment" {
    const image: Image = try .read("P6\n# by hand\n2 1\n255\n" ++ "abcdef");
    try std.testing.expectEqual(2, image.wide);
    try std.testing.expectEqualStrings("abcdef", image.pixels);
    try std.testing.expectError(error.NotAPpm, Image.read("P3 2 1 255\n1 2 3"));
    try std.testing.expectError(error.NotAPpm, Image.read("P6 2 #"));
    try std.testing.expectError(error.NotAPpm, Image.read("P6 0 4 255\n"));
    try std.testing.expectError(error.TooShort, Image.read("P6 2 2 255\nabcdef"));
}

test "the middle of a wide picture, as an average" {
    // 128 x 64: red is on the left and on the right, where it's cut off. In the middle, black and white columns take turns.
    var pixels: [3 * 128 * 64]u8 = undefined;
    for (0..64) |y| for (0..128) |x| {
        const white: u8 = if (x % 2 == 0) 0 else 200;
        pixels[3 * (y * 128 + x) ..][0..3].* = if (x < 32 or x >= 96) .{ 255, 0, 0 } else @splat(white);
    };
    const small = (Image{ .wide = 128, .high = 64, .pixels = &pixels }).small();
    for (small) |v| try std.testing.expectEqual(100, v);
}

test "a tiny picture gets larger" {
    const small = (Image{ .wide = 1, .high = 3, .pixels = &.{ 0, 0, 0, 7, 8, 9, 0, 0, 0 } }).small();
    try std.testing.expectEqual(7, small[0]);
    try std.testing.expectEqual(9, small[3071]);
}
// #endregion test
