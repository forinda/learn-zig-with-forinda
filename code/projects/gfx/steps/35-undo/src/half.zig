//! A picture in the terminal, with two pixels in each character.

const std = @import("std");
const Color = @import("color.zig").Color;
const Picture = @import("picture.zig").Picture;

// #region show
/// `▀` fills the upper half of a character. So its own colour is one pixel, and the colour behind it is the one below.
pub fn show(picture: Picture, out: *std.Io.Writer) !void {
    var top: usize = 0;
    while (top < picture.height) : (top += 2) {
        // What the terminal paints with right now. Say it again only if it changes.
        var above: ?Color = null;
        var below: ?Color = null;
        for (0..picture.width) |column| {
            const a = picture.colors[top * picture.width + column];
            if (!std.meta.eql(above, a)) try out.print("\x1b[38;2;{d};{d};{d}m", .{ a.r, a.g, a.b });
            above = a;
            // With an odd number of rows, the last one has nothing below it.
            if (top + 1 < picture.height) {
                const b = picture.colors[(top + 1) * picture.width + column];
                if (!std.meta.eql(below, b)) try out.print("\x1b[48;2;{d};{d};{d}m", .{ b.r, b.g, b.b });
                below = b;
            }
            try out.writeAll("▀");
        }
        try out.writeAll("\x1b[0m\n");
    }
}

/// How many lines `show` writes.
pub fn lines(picture: Picture) usize {
    return (picture.height + 1) / 2;
}
// #endregion show

// #region test
const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const blue: Color = .{ .r = 0, .g = 0, .b = 255 };

fn expectShown(width: u31, height: u31, colors: []const Color, expected: []const u8) !void {
    const gpa = std.testing.allocator;
    const picture: Picture = try .init(gpa, width, height, red);
    defer picture.deinit(gpa);
    @memcpy(picture.colors, colors);
    var buffer: [256]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    try show(picture, &out);
    try std.testing.expectEqualStrings(expected, out.buffered());
}

test "one character for two pixels" {
    try expectShown(1, 2, &.{ red, blue }, "\x1b[38;2;255;0;0m\x1b[48;2;0;0;255m▀\x1b[0m\n");
}

test "a colour that stays the same is sent only once" {
    try expectShown(3, 2, &.{ red, red, red, blue, blue, blue }, "\x1b[38;2;255;0;0m\x1b[48;2;0;0;255m▀▀▀\x1b[0m\n");
}

test "an odd number of rows: nothing below the last one" {
    try expectShown(1, 1, &.{red}, "\x1b[38;2;255;0;0m▀\x1b[0m\n");
}
// #endregion test
