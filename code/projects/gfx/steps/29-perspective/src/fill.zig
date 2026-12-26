//! Triangles filled with pixels, and their corners' colours mixed in between.

const std = @import("std");
const Color = @import("color.zig").Color;
const light = @import("light.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;

pub const Corner = struct { at: Pixel, color: Color };

// #region fill
pub fn triangle(picture: Picture, a: Corner, b: Corner, c: Corner) void {
    const whole = cross(a.at, b.at, c.at);
    if (whole == 0) return; // it's flat
    // The other way round: swap two corners, and it's the right way.
    if (whole < 0) return triangle(picture, a, c, b);

    // Only the pixels in the box around it, and only those in the picture.
    const left = @max(0, @min(a.at.x, b.at.x, c.at.x));
    const right = @min(picture.width - 1, @max(a.at.x, b.at.x, c.at.x));
    const top = @max(0, @min(a.at.y, b.at.y, c.at.y));
    const bottom = @min(picture.height - 1, @max(a.at.y, b.at.y, c.at.y));

    var y: i32 = top;
    while (y <= bottom) : (y += 1) {
        var x: i32 = left;
        while (x <= right) : (x += 1) {
            const p: Pixel = .{ .x = x, .y = y };
            // The area across from each corner. The three together are the whole one.
            const for_a = cross(b.at, c.at, p);
            const for_b = cross(c.at, a.at, p);
            const for_c = cross(a.at, b.at, p);
            if (!inside(for_a, b.at, c.at) or !inside(for_b, c.at, a.at) or !inside(for_c, a.at, b.at)) continue;
            picture.set(p, mixed(.{ a.color, b.color, c.color }, .{ part(for_a, whole), part(for_b, whole), part(for_c, whole) }));
        }
    }
}

/// Twice the area of a triangle. Rows count down, so it's above 0 if the corners go round to the right on the screen.
fn cross(a: Pixel, b: Pixel, p: Pixel) i64 {
    return @as(i64, b.x - a.x) * (p.y - a.y) - @as(i64, b.y - a.y) * (p.x - a.x);
}

/// A pixel exactly on an edge belongs to only one of the two triangles there: the one that has the edge on its left, or
/// a flat one at its top.
fn inside(area: i64, from: Pixel, to: Pixel) bool {
    const ours = to.y < from.y or (to.y == from.y and to.x > from.x);
    return area > 0 or (area == 0 and ours);
}
// #endregion fill

// #region mixed
fn part(area: i64, whole: i64) f32 {
    return @as(f32, @floatFromInt(area)) / @as(f32, @floatFromInt(whole));
}

/// The three colours, each with its share. The shares together are 1.
fn mixed(colors: [3]Color, shares: [3]f32) Color {
    var r: f32 = 0;
    var g: f32 = 0;
    var b: f32 = 0;
    for (colors, shares) |color, share| {
        r += light.amount(color.r) * share;
        g += light.amount(color.g) * share;
        b += light.amount(color.b) * share;
    }
    return .{ .r = light.numberFor(r), .g = light.numberFor(g), .b = light.numberFor(b) };
}
// #endregion mixed

// #region test
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const green: Color = .{ .r = 0, .g = 255, .b = 0 };
const blue: Color = .{ .r = 0, .g = 0, .b = 255 };

fn count(picture: Picture) usize {
    var some: usize = 0;
    for (picture.colors) |color| some += @intFromBool(!std.meta.eql(color, black));
    return some;
}

fn plain(x: i32, y: i32) Corner {
    return .{ .at = .{ .x = x, .y = y }, .color = white };
}

test "two triangles make a square: no gap, and no pixel twice" {
    const gpa = std.testing.allocator;
    var sum: usize = 0;
    const both: Picture = try .init(gpa, 14, 14, black);
    defer both.deinit(gpa);
    for ([_][3]Corner{
        .{ plain(2, 2), plain(12, 2), plain(12, 12) },
        .{ plain(2, 2), plain(12, 12), plain(2, 12) },
    }) |t| {
        const one: Picture = try .init(gpa, 14, 14, black);
        defer one.deinit(gpa);
        triangle(one, t[0], t[1], t[2]);
        triangle(both, t[0], t[1], t[2]);
        sum += count(one);
    }
    try std.testing.expectEqual(100, count(both));
    try std.testing.expectEqual(100, sum);
}

test "either way round, and half outside of the picture" {
    const gpa = std.testing.allocator;
    const one: Picture = try .init(gpa, 8, 8, black);
    defer one.deinit(gpa);
    const other: Picture = try .init(gpa, 8, 8, black);
    defer other.deinit(gpa);
    triangle(one, plain(-5, 1), plain(6, -4), plain(5, 20));
    triangle(other, plain(-5, 1), plain(5, 20), plain(6, -4));
    try std.testing.expectEqualSlices(Color, one.colors, other.colors);
    try std.testing.expect(count(one) > 0);
}

test "in the middle, every corner has a third" {
    const gpa = std.testing.allocator;
    const picture: Picture = try .init(gpa, 10, 10, black);
    defer picture.deinit(gpa);
    triangle(
        picture,
        .{ .at = .{ .x = 0, .y = 0 }, .color = red },
        .{ .at = .{ .x = 9, .y = 0 }, .color = green },
        .{ .at = .{ .x = 0, .y = 9 }, .color = blue },
    );
    const third = light.numberFor(1.0 / 3.0);
    try std.testing.expectEqual(Color{ .r = third, .g = third, .b = third }, picture.at(.{ .x = 3, .y = 3 }).?.*);
    try std.testing.expectEqual(red, picture.at(.{ .x = 0, .y = 0 }).?.*);
}
// #endregion test
