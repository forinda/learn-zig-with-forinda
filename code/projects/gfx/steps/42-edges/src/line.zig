//! Which pixels make a straight line, with whole numbers only.

const std = @import("std");
const Color = @import("color.zig").Color;
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;

// #region line
/// Goes along a line, pixel by pixel.
pub const Line = struct {
    at: Pixel,
    /// One step along the longer side, and one along the shorter side.
    along: Pixel,
    aside: Pixel,
    /// How many pixels the line goes along, and how many aside.
    long: u31,
    short: u31,
    /// How far it's behind the true line, in parts of `long`. Below 0, it's ahead.
    owed: i32 = 0,
    left: u32,

    pub fn between(from: Pixel, to: Pixel) Line {
        const wide: u31 = @intCast(@abs(to.x - from.x));
        const high: u31 = @intCast(@abs(to.y - from.y));
        const across: Pixel = .{ .x = std.math.sign(to.x - from.x), .y = 0 };
        const down: Pixel = .{ .x = 0, .y = std.math.sign(to.y - from.y) };
        const flat = wide >= high;
        return .{
            .at = from,
            .along = if (flat) across else down,
            .aside = if (flat) down else across,
            .long = @max(wide, high),
            .short = @min(wide, high),
            .left = @as(u32, @max(wide, high)) + 1,
        };
    }

    pub fn next(line: *Line) ?Pixel {
        if (line.left == 0) return null;
        line.left -= 1;
        const here = line.at;
        line.at = .{ .x = here.x + line.along.x, .y = here.y + line.along.y };
        line.owed += line.short;
        // More than half a pixel behind: one step aside, and that's a whole pixel paid.
        if (2 * line.owed > line.long) {
            line.at = .{ .x = line.at.x + line.aside.x, .y = line.at.y + line.aside.y };
            line.owed -= line.long;
        }
        return here;
    }
};
// #endregion line

// #region draw
pub fn draw(picture: Picture, from: Pixel, to: Pixel, color: Color) void {
    var line: Line = .between(from, to);
    while (line.next()) |p| picture.set(p, color);
}
// #endregion draw

// #region test
fn expectLine(from: Pixel, to: Pixel, expected: []const Pixel) !void {
    var line: Line = .between(from, to);
    for (expected) |p| try std.testing.expectEqual(p, line.next());
    try std.testing.expectEqual(null, line.next());
}

test "5 along and 2 down" {
    try expectLine(.{ .x = 0, .y = 0 }, .{ .x = 5, .y = 2 }, &.{
        .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 2, .y = 1 },
        .{ .x = 3, .y = 1 }, .{ .x = 4, .y = 2 }, .{ .x = 5, .y = 2 },
    });
}

test "a single pixel" {
    try expectLine(.{ .x = 3, .y = 3 }, .{ .x = 3, .y = 3 }, &.{.{ .x = 3, .y = 3 }});
}

test "in every direction it ends at the end, and it's never more than half a pixel off" {
    for (0..21) |i| for (0..21) |j| {
        const to: Pixel = .{ .x = @as(i32, @intCast(i)) - 10, .y = @as(i32, @intCast(j)) - 10 };
        var line: Line = .between(.{ .x = 0, .y = 0 }, to);
        const long = line.long;
        var last: Pixel = undefined;
        var count: u32 = 0;
        while (line.next()) |p| {
            // How far it's from the true line, up and down or left and right, is the cross product / long.
            try std.testing.expect(2 * @abs(p.x * to.y - p.y * to.x) <= long);
            last = p;
            count += 1;
        }
        try std.testing.expectEqual(to, last);
        try std.testing.expectEqual(long + 1, count);
    };
}
// #endregion test
