//! A rider on a bike, written as text.

const std = @import("std");
const Color = @import("color.zig").Color;
const sprite_ = @import("sprite.zig");
const Palette = sprite_.Palette;
const Sprite = sprite_.Sprite;

// #region rider
pub const palette: Palette = .{
    .marks = "korsbwg",
    .colors = &.{
        hex("23262f"), // k: tyres and shorts
        hex("f8682f"), // o: helmet
        hex("d23c32"), // r: frame
        hex("e8b48c"), // s: skin
        hex("2f6fe0"), // b: jersey
        hex("f5f3ea"), // w: white
        hex("8c93a3"), // g: hubs
    },
};

pub const text =
    \\........ooo.......
    \\.......ooooo......
    \\.......osss.......
    \\.....bbb.s........
    \\....bbbbbb........
    \\....bwwbbssss.....
    \\....bbbb....s.....
    \\....kkk.....kk....
    \\....kkkrrrrrr.....
    \\..kkkskr...rkkkk..
    \\.k...rss..rrk...k.
    \\k...r..rsr.k.r...k
    \\k..grrrrrs.k..g..k
    \\k......kkk.k.....k
    \\.k...k......k...k.
    \\..kkk........kkk..
;

fn hex(comptime digits: []const u8) Color {
    return comptime Color.parse("#" ++ digits) catch unreachable;
}
// #endregion rider

// #region test
test "the rider is a proper sprite" {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .parse(gpa, palette, text);
    defer sprite.deinit(gpa);
    try std.testing.expectEqual(18, sprite.width);
    try std.testing.expectEqual(16, sprite.height);
}
// #endregion test
