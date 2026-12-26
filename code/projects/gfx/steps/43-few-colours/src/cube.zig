//! A cube that turns: which sides face you, and how bright they are.

const std = @import("std");
const ball = @import("ball.zig");
const Canvas = @import("canvas.zig").Canvas;
const Point = @import("geometry.zig").Point;
const Triangle = @import("triangle.zig").Triangle;
const turn = @import("turn.zig");
const Arrow3 = ball.Arrow3;

// #region cross3
/// The arrow that's square to both `a` and `b`. Curl the fingers of your right hand from `a` to `b`: it's your thumb.
pub fn cross3(a: Arrow3, b: Arrow3) Arrow3 {
    return .{
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    };
}
// #endregion cross3

// #region corners
/// Corner 0 is left, down and far. Bit 0 of the number is right, bit 1 up, and bit 2 near.
fn corner(i: usize) Arrow3 {
    const size = 2.9;
    return .{
        if (i & 1 != 0) size else -size,
        if (i & 2 != 0) size else -size,
        if (i & 4 != 0) size else -size,
    };
}

/// The six sides. Seen from outside, the corners of each go round to the left.
pub const sides = [_][4]usize{
    .{ 4, 5, 7, 6 }, .{ 1, 0, 2, 3 }, .{ 5, 1, 3, 7 }, .{ 0, 4, 6, 2 }, .{ 6, 7, 3, 2 }, .{ 0, 1, 5, 4 },
};

/// Turned round the upright line by `a`, and then tipped towards you by `tip`.
fn turned(p: Arrow3, a: f32, tip: f32) Arrow3 {
    const round = turn.turned(.{ .x = p[0], .y = p[2] }, a);
    const side = turn.turned(.{ .x = p[1], .y = round.y }, tip);
    return .{ round.x, side.x, side.y };
}
// #endregion corners

// #region draw
/// Where the light comes from: a little from the left, from above, and mostly from you. 1 long.
const light: Arrow3 = .{ -0.36, 0.48, 0.8 };

pub fn draw(a: f32, tip: f32) Canvas {
    var corners: [8]Arrow3 = undefined;
    for (&corners, 0..) |*p, i| p.* = turned(corner(i), a, tip);
    return box(corners);
}

/// Any box, from where its corners are now, numbered as in `corner`.
pub fn box(corners: [8]Arrow3) Canvas {
    var canvas: Canvas = .{};
    for (sides) |side| {
        var p: [4]Arrow3 = undefined;
        for (side, &p) |i, *q| q.* = corners[i];

        const out = cross3(p[1] - p[0], p[3] - p[0]);
        if (out[2] <= 0) continue; // it faces away from you
        const length = @sqrt(ball.dot3(out, out));
        const mark = ball.shade(ball.dot3(out, light) / length);

        fill(&canvas, .{ .a = flat(p[0]), .b = flat(p[1]), .c = flat(p[2]) }, mark);
        fill(&canvas, .{ .a = flat(p[0]), .b = flat(p[2]), .c = flat(p[3]) }, mark);
    }
    return canvas;
}

/// Where you see it: leave out how near it is.
fn flat(p: Arrow3) Point {
    return .{ .x = p[0], .y = p[1] };
}
// #endregion draw

// #region fill
/// Marks every place in the triangle.
pub fn fill(canvas: *Canvas, t: Triangle, mark: u8) void {
    for (0..Canvas.height) |row| {
        for (0..Canvas.width) |column| {
            const x = (@as(f32, @floatFromInt(column)) - 11) / 2;
            const y = 5 - @as(f32, @floatFromInt(row));
            if (t.contains(.{ .x = x, .y = y })) canvas.cells[row][column] = mark;
        }
    }
}
// #endregion fill

// #region test
test "square to both, and the thumb of the right hand" {
    try std.testing.expectEqual(Arrow3{ 0, 0, 1 }, cross3(.{ 1, 0, 0 }, .{ 0, 1, 0 }));
    const a: Arrow3 = .{ 1, 2, 3 };
    const b: Arrow3 = .{ -2, 0, 5 };
    try std.testing.expectEqual(0, ball.dot3(cross3(a, b), a));
    try std.testing.expectEqual(0, ball.dot3(cross3(a, b), b));
}

test "every side of the cube faces away from its middle" {
    for (sides) |side| {
        const p = corner(side[0]);
        const out = cross3(corner(side[1]) - p, corner(side[3]) - p);
        try std.testing.expect(ball.dot3(out, p) > 0);
    }
}
// #endregion test
