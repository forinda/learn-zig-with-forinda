//! Pictures from files, and the first things to do with them.

const std = @import("std");
const Color = @import("color.zig").Color;
const light = @import("light.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;

// #region read
/// The most pixels it takes, about as many as a good camera makes.
const most = 100_000_000;

/// Reads a PPM file, the kind with bytes that `Picture.save` writes.
pub fn read(gpa: std.mem.Allocator, bytes: []const u8) !Picture {
    if (!std.mem.startsWith(u8, bytes, "P6")) return error.NotAPicture;
    var i: usize = 2;
    const width = try number(bytes, &i);
    const height = try number(bytes, &i);
    if (try number(bytes, &i) != 255) return error.NotOneByteForEachColor;
    if (width == 0 or height == 0 or @as(u64, width) * height > most) return error.BadSize;

    // Exactly one space or line end, and then the pixels.
    i += 1;
    const pixels = @as(usize, width) * height;
    if (bytes.len < i or bytes.len - i < 3 * pixels) return error.PixelsMissing;
    const picture: Picture = try .init(gpa, width, height, .{ .r = 0, .g = 0, .b = 0 });
    for (picture.colors, 0..) |*color, k| {
        const three = bytes[i + 3 * k ..][0..3];
        color.* = .{ .r = three[0], .g = three[1], .b = three[2] };
    }
    return picture;
}

/// The next number. Before it there may be spaces, line ends, and notes from `#` to the end of the line.
fn number(bytes: []const u8, i: *usize) !u31 {
    while (i.* < bytes.len) : (i.* += 1) switch (bytes[i.*]) {
        ' ', '\t', '\r', '\n' => {},
        '#' => i.* = std.mem.indexOfScalarPos(u8, bytes, i.*, '\n') orelse return error.NotANumber,
        else => break,
    };
    const start = i.*;
    while (i.* < bytes.len and std.ascii.isDigit(bytes[i.*])) i.* += 1;
    return std.fmt.parseInt(u31, bytes[start..i.*], 10) catch error.NotANumber;
}
// #endregion read

// #region gray
/// How bright a colour looks, as light from 0 to 1. Green counts most, and blue hardly at all.
pub fn brightness(color: Color) f32 {
    return 0.2126 * light.amount(color.r) + 0.7152 * light.amount(color.g) + 0.0722 * light.amount(color.b);
}

/// The grey that looks as bright.
pub fn gray(color: Color) Color {
    const n = light.numberFor(brightness(color));
    return .{ .r = n, .g = n, .b = n };
}

pub fn makeGray(picture: Picture) void {
    for (picture.colors) |*color| color.* = gray(color.*);
}
// #endregion gray

// #region move
/// Left and right change places.
pub fn flip(picture: Picture) void {
    for (0..picture.height) |y| std.mem.reverse(Color, picture.colors[y * picture.width ..][0..picture.width]);
}

/// A quarter turn to the right: a new picture, as wide as the old one is high.
pub fn turn(gpa: std.mem.Allocator, picture: Picture) !Picture {
    const turned: Picture = try .init(gpa, picture.height, picture.width, .{ .r = 0, .g = 0, .b = 0 });
    for (turned.colors, 0..) |*color, i| {
        const x = i % turned.width;
        const y = i / turned.width;
        // The first column, read from the bottom up, becomes the first row.
        color.* = picture.colors[(picture.height - 1 - x) * picture.width + y];
    }
    return turned;
}

/// A piece of a picture. Null if it goes over the edge.
pub fn crop(gpa: std.mem.Allocator, picture: Picture, corner: Pixel, width: u31, height: u31) !?Picture {
    if (width == 0 or height == 0 or corner.x < 0 or corner.y < 0) return null;
    if (corner.x > @as(i32, picture.width) - width or corner.y > @as(i32, picture.height) - height) return null;
    const piece: Picture = try .init(gpa, width, height, .{ .r = 0, .g = 0, .b = 0 });
    const left: usize = @intCast(corner.x);
    const top: usize = @intCast(corner.y);
    for (0..height) |y| {
        const from = (top + y) * picture.width + left;
        @memcpy(piece.colors[y * width ..][0..width], picture.colors[from..][0..width]);
    }
    return piece;
}
// #endregion move

// #region test
const a: Color = .{ .r = 255, .g = 0, .b = 0 };
const b: Color = .{ .r = 0, .g = 255, .b = 0 };
const c: Color = .{ .r = 0, .g = 0, .b = 255 };
const d: Color = .{ .r = 9, .g = 10, .b = 13 };

test "written and read back, it's the same" {
    const gpa = std.testing.allocator;
    var colors = [_]Color{ a, b, c, d, d, a };
    const picture: Picture = .{ .width = 3, .height = 2, .colors = &colors };
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try picture.save(&out.writer);
    const again = try read(gpa, out.written());
    defer again.deinit(gpa);
    try std.testing.expectEqual(3, again.width);
    try std.testing.expectEqualSlices(Color, &colors, again.colors);
}

test "notes in the file, and what isn't a picture" {
    const gpa = std.testing.allocator;
    const picture = try read(gpa, "P6\n# made by hand\n1 # wide\n 2\n255\nabcdef");
    defer picture.deinit(gpa);
    try std.testing.expectEqual(Color{ .r = 'd', .g = 'e', .b = 'f' }, picture.colors[1]);
    for ([_]struct { []const u8, anyerror }{
        .{ "", error.NotAPicture },
        .{ "\xff\xd8\xff JPEG", error.NotAPicture },
        .{ "P6", error.NotANumber },
        .{ "P6 # no end", error.NotANumber },
        .{ "P6 -1 2 255\n", error.NotANumber },
        .{ "P6 1 1 65535\nabcdef", error.NotOneByteForEachColor },
        .{ "P6 0 5 255\n", error.BadSize },
        .{ "P6 2000000000 2000000000 255\n", error.BadSize },
        .{ "P6 1 2 255\nabcde", error.PixelsMissing },
        .{ "P6 1 2 255", error.PixelsMissing },
    }) |case| try std.testing.expectError(case[1], read(gpa, case[0]));
}

test "grey looks as bright as the colour, and grey stays as it is" {
    try std.testing.expectApproxEqAbs(brightness(b), brightness(gray(b)), 0.005);
    try std.testing.expect(brightness(b) > 9 * brightness(c));
    for (0..256) |i| {
        const some: Color = .{ .r = @intCast(i), .g = @intCast(i), .b = @intCast(i) };
        try std.testing.expectEqual(some, gray(some));
    }
}

test "a quarter turn, and four of them" {
    const gpa = std.testing.allocator;
    var colors = [_]Color{ a, b, c, d, a, b };
    var picture: Picture = .{ .width = 3, .height = 2, .colors = try gpa.dupe(Color, &colors) };
    defer picture.deinit(gpa);
    // a b c     d a
    // d a b  →  a b
    //           b c
    for (0..4) |i| {
        const turned = try turn(gpa, picture);
        picture.deinit(gpa);
        picture = turned;
        if (i == 0) try std.testing.expectEqualSlices(Color, &.{ d, a, a, b, b, c }, picture.colors);
    }
    try std.testing.expectEqualSlices(Color, &colors, picture.colors);
}

test "twice flipped is as before, and a piece from the middle" {
    const gpa = std.testing.allocator;
    var colors = [_]Color{ a, b, c, d, a, b };
    const picture: Picture = .{ .width = 3, .height = 2, .colors = &colors };
    flip(picture);
    try std.testing.expectEqualSlices(Color, &.{ c, b, a, b, a, d }, &colors);
    flip(picture);
    const piece = (try crop(gpa, picture, .{ .x = 1, .y = 0 }, 2, 2)).?;
    defer piece.deinit(gpa);
    try std.testing.expectEqualSlices(Color, &.{ b, c, a, b }, piece.colors);
    try std.testing.expectEqual(null, try crop(gpa, picture, .{ .x = 2, .y = 0 }, 2, 2));
    try std.testing.expectEqual(null, try crop(gpa, picture, .{ .x = 0, .y = 0 }, 1, 3));
}
// #endregion test
