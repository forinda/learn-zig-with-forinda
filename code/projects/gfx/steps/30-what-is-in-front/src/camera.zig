//! From a place in space to a pixel.

const std = @import("std");
const angle = @import("angle.zig");
const Arrow3 = @import("ball.zig").Arrow3;
const Pixel = @import("picture.zig").Pixel;

// #region camera
/// It looks straight ahead. A place is how far to the right, how far up, and how far **ahead**, in metres.
pub const Camera = struct {
    at: Arrow3,
    /// The pixel in the middle of the picture.
    middle: Pixel,
    /// How many pixels one metre gets at a distance of one metre.
    zoom: f32,

    /// Nothing nearer than this is seen, and nothing behind you.
    pub const near = 1;

    /// For a picture of this size. `view` is the angle it sees from top to bottom, in degrees.
    pub fn of(width: u31, height: u31, at: Arrow3, view: f32) Camera {
        return .{
            .at = at,
            .middle = .{ .x = width / 2, .y = height / 2 },
            .zoom = @as(f32, @floatFromInt(height)) / 2 / @tan(angle.radians(view / 2)),
        };
    }

    /// The pixel where you see a place.
    pub fn see(camera: Camera, place: Arrow3) ?Pixel {
        const way = place - camera.at;
        if (way[2] < near) return null;
        const size = camera.zoom / way[2]; // pixels for each metre, that far away
        return .{
            .x = camera.middle.x + @as(i32, @intFromFloat(@round(way[0] * size))),
            .y = camera.middle.y - @as(i32, @intFromFloat(@round(way[1] * size))), // rows count down
        };
    }
};
// #endregion camera

// #region test
// 100 pixels high and a view of 90 degrees: one metre at one metre is 50 pixels.
const eye: Camera = .of(200, 100, .{ 0, 2, 0 }, 90);

test "twice as far is half as tall" {
    for ([_]f32{ 5, 10, 20 }, [_]i32{ 40, 20, 10 }) |ahead, tall| {
        const foot = eye.see(.{ 3, 0, ahead }).?;
        const top = eye.see(.{ 3, 4, ahead }).?;
        try std.testing.expectEqual(tall, foot.y - top.y);
    }
}

test "what's as high as your eye is always on the middle row" {
    for (1..100) |i| {
        const there = eye.see(.{ 7, 2, @floatFromInt(i) }).?;
        try std.testing.expectEqual(50, there.y);
    }
}

test "the two edges of a road meet far away" {
    const left = eye.see(.{ -3, 0, 5000 }).?;
    const right = eye.see(.{ 3, 0, 5000 }).?;
    try std.testing.expectEqual(left, right);
    try std.testing.expectEqual(eye.middle, left);
}

test "behind you there's nothing to see" {
    try std.testing.expectEqual(null, eye.see(.{ 1, 3, -5 }));
    try std.testing.expectEqual(null, eye.see(.{ 1, 3, 0 }));
}
// #endregion test
