//! Pictures made of letters: the more ink a letter has, the brighter it is.

const std = @import("std");
const photo = @import("photo.zig");
const Picture = @import("picture.zig").Picture;
const resize = @import("resize.zig");

// #region letters
/// How much of its cell each letter fills, in hundredths. Measured, as the average of two fonts for terminals.
const letters = [_]struct { char: u8, ink: f32 }{
    .{ .char = ' ', .ink = 0 },  .{ .char = '.', .ink = 2 },  .{ .char = ':', .ink = 4 },
    .{ .char = '!', .ink = 8 },  .{ .char = 'c', .ink = 12 }, .{ .char = 'o', .ink = 16 },
    .{ .char = 'O', .ink = 21 }, .{ .char = '@', .ink = 26 },
};
const most = letters[letters.len - 1].ink;

/// The letter that comes closest to this much light, from 0 to 1.
pub fn letter(light: f32) u8 {
    var best = letters[0];
    for (letters) |some| {
        if (@abs(some.ink - light * most) < @abs(best.ink - light * most)) best = some;
    }
    return best.char;
}
// #endregion letters

// #region draw
/// White letters on black, or black ones on white paper?
pub const Ground = enum { dark, paper };

/// The picture in letters, so many in each line. A cell is twice as tall as it's wide, so there are half as many lines.
pub fn draw(gpa: std.mem.Allocator, picture: Picture, columns: u31, ground: Ground, out: *std.Io.Writer) !void {
    const lines: u31 = @intCast(@max((@as(u64, picture.height) * columns + picture.width) / (2 * picture.width), 1));
    const small = try resize.average(gpa, picture, columns, lines);
    defer small.deinit(gpa);

    // The brightest place gets the letter with the most ink. Otherwise nothing would ever get bright.
    var brightest: f32 = 0.0001;
    for (small.colors) |color| brightest = @max(brightest, photo.brightness(color));
    for (small.colors, 1..) |color, i| {
        const light = photo.brightness(color) / brightest;
        try out.writeByte(letter(if (ground == .dark) light else 1 - light));
        if (i % columns == 0) try out.writeByte('\n');
    }
}
// #endregion draw

// #region test
test "more light never gives less ink" {
    try std.testing.expectEqual(' ', letter(0));
    try std.testing.expectEqual('@', letter(1));
    var before: usize = 0;
    for (0..101) |i| {
        const char = letter(@as(f32, @floatFromInt(i)) / 100);
        const now = for (letters, 0..) |some, k| {
            if (some.char == char) break k;
        } else unreachable;
        try std.testing.expect(now >= before);
        before = now;
    }
    try std.testing.expectEqual(letters.len - 1, before);
}

test "a square has half as many lines as columns" {
    const gpa = std.testing.allocator;
    const picture: Picture = try .init(gpa, 40, 40, .{ .r = 0, .g = 0, .b = 0 });
    defer picture.deinit(gpa);
    // The right half is white.
    for (picture.colors, 0..) |*color, i| if (i % 40 >= 20) {
        color.* = .{ .r = 255, .g = 255, .b = 255 };
    };
    var text: std.Io.Writer.Allocating = .init(gpa);
    defer text.deinit();
    try draw(gpa, picture, 8, .dark, &text.writer);
    try std.testing.expectEqualStrings("    @@@@\n    @@@@\n    @@@@\n    @@@@\n", text.written());
    text.clearRetainingCapacity();
    try draw(gpa, picture, 4, .paper, &text.writer);
    try std.testing.expectEqualStrings("@@  \n@@  \n", text.written());
}
// #endregion test
