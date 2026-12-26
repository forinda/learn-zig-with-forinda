//! Little pictures that you write as text: one character for each pixel.

const std = @import("std");
const Color = @import("color.zig").Color;
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;

// #region palette
/// The colours of a sprite. Each has a character, its **mark**.
pub const Palette = struct {
    marks: []const u8,
    colors: []const Color,

    /// Null for a mark that isn't in the palette, and for `clear`.
    pub fn colorOf(palette: Palette, mark: u8) ?Color {
        const i = std.mem.indexOfScalar(u8, palette.marks, mark) orelse return null;
        return palette.colors[i];
    }
};

/// The mark for "nothing here": you see what's behind it.
pub const clear = '.';
// #endregion palette

// #region sprite
pub const Sprite = struct {
    width: u31,
    height: u31,
    /// Row after row, a mark for each pixel.
    marks: []u8,

    /// All clear.
    pub fn init(gpa: std.mem.Allocator, width: u31, height: u31) !Sprite {
        const marks = try gpa.alloc(u8, @as(usize, width) * height);
        @memset(marks, clear);
        return .{ .width = width, .height = height, .marks = marks };
    }

    pub fn deinit(sprite: Sprite, gpa: std.mem.Allocator) void {
        gpa.free(sprite.marks);
    }

    /// From text: one line for each row, and all of them equally long.
    pub fn parse(gpa: std.mem.Allocator, palette: Palette, text: []const u8) !Sprite {
        const rows = std.mem.trimEnd(u8, text, "\n");
        if (rows.len == 0) return error.Empty;
        const width = std.mem.indexOfScalar(u8, rows, '\n') orelse rows.len;
        const height = std.mem.count(u8, rows, "\n") + 1;

        const sprite: Sprite = try .init(gpa, @intCast(width), @intCast(height));
        errdefer sprite.deinit(gpa);
        var lines = std.mem.splitScalar(u8, rows, '\n');
        var row: usize = 0;
        while (lines.next()) |line| : (row += 1) {
            if (line.len != width) return error.RowsNotEquallyLong;
            for (line) |mark| if (mark != clear and palette.colorOf(mark) == null) return error.UnknownMark;
            @memcpy(sprite.marks[row * width ..][0..width], line);
        }
        return sprite;
    }

    /// Back to text.
    pub fn write(sprite: Sprite, out: *std.Io.Writer) !void {
        for (0..sprite.height) |row| {
            try out.writeAll(sprite.marks[row * sprite.width ..][0..sprite.width]);
            try out.writeByte('\n');
        }
    }

    /// The mark at a pixel, to read or change. Null if it's outside.
    pub fn at(sprite: Sprite, p: Pixel) ?*u8 {
        if (p.x < 0 or p.y < 0 or p.x >= sprite.width or p.y >= sprite.height) return null;
        const row: usize = @intCast(p.y);
        const column: usize = @intCast(p.x);
        return &sprite.marks[row * sprite.width + column];
    }

    /// Paints it into a picture, with its top left corner at `where`. What's clear is left as it is.
    pub fn stamp(sprite: Sprite, palette: Palette, picture: Picture, where: Pixel) void {
        for (sprite.marks, 0..) |mark, i| {
            const color = palette.colorOf(mark) orelse continue;
            const column: i32 = @intCast(i % sprite.width);
            const row: i32 = @intCast(i / sprite.width);
            picture.set(.{ .x = where.x + column, .y = where.y + row }, color);
        }
    }
};
// #endregion sprite

// #region test
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const red: Color = .{ .r = 230, .g = 60, .b = 50 };
const two: Palette = .{ .marks = "rw", .colors = &.{ red, white } };

test "from text to a sprite, and back to the same text" {
    const text = ".r.\nrwr\n.r.\nr.r\n";
    const sprite: Sprite = try .parse(std.testing.allocator, two, text);
    defer sprite.deinit(std.testing.allocator);
    try std.testing.expectEqual(3, sprite.width);
    try std.testing.expectEqual(4, sprite.height);
    var buffer: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    try sprite.write(&out);
    try std.testing.expectEqualStrings(text, out.buffered());
}

test "text that isn't a sprite" {
    try std.testing.expectError(error.Empty, Sprite.parse(std.testing.allocator, two, "\n"));
    try std.testing.expectError(error.RowsNotEquallyLong, Sprite.parse(std.testing.allocator, two, "rr\nr\n"));
    try std.testing.expectError(error.UnknownMark, Sprite.parse(std.testing.allocator, two, "rx\n"));
}

test "you see through what's clear, and what's outside of the picture is left out" {
    const sprite: Sprite = try .parse(std.testing.allocator, two, "r.\n.w\n");
    defer sprite.deinit(std.testing.allocator);
    const sky: Color = .{ .r = 80, .g = 140, .b = 220 };
    const picture: Picture = try .init(std.testing.allocator, 3, 2, sky);
    defer picture.deinit(std.testing.allocator);
    sprite.stamp(two, picture, .{ .x = 0, .y = 0 });
    sprite.stamp(two, picture, .{ .x = 2, .y = 1 });
    try std.testing.expectEqualSlices(Color, &.{ red, sky, sky, sky, white, red }, picture.colors);
}
// #endregion test
