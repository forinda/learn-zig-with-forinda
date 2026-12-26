//! A road to the horizon, with poles beside it and fog at the end.

const std = @import("std");
const Arrow3 = @import("ball.zig").Arrow3;
const blend = @import("blend.zig");
const Camera = @import("camera.zig").Camera;
const Color = @import("color.zig").Color;
const fill = @import("fill.zig");
const light = @import("light.zig");
const Picture = @import("picture.zig").Picture;

const sky: Color = .{ .r = 80, .g = 140, .b = 220 };
const mist: Color = .{ .r = 205, .g = 215, .b = 230 };
const grass = [_]Color{ .{ .r = 60, .g = 120, .b = 50 }, .{ .r = 75, .g = 140, .b = 60 } };
const stone = [_]Color{ .{ .r = 70, .g = 70, .b = 78 }, .{ .r = 82, .g = 82, .b = 90 } };
const paint: Color = .{ .r = 240, .g = 240, .b = 230 };
const wood: Color = .{ .r = 110, .g = 70, .b = 40 };

// #region draw
const strip = 4; // metres
const far = 200;

/// What a driver sees after `driven` metres.
pub fn draw(picture: Picture, driven: f32) void {
    const camera: Camera = .of(picture.width, picture.height, .{ 1.5, 1.6, 0 }, 55);
    for (picture.colors, 0..) |*color, i| {
        const row: f32 = @floatFromInt(i / picture.width);
        color.* = light.mix(sky, mist, @min(1, row / @as(f32, @floatFromInt(camera.middle.y))));
    }

    // From far to near, so that near things cover what's behind them.
    var ahead: f32 = far - @mod(driven, strip);
    while (ahead > -strip) : (ahead -= strip) {
        const number: usize = @intFromFloat(@round((driven + ahead) / strip));
        const from = @max(ahead, Camera.near);
        const to = ahead + strip;
        if (to <= from) continue;
        flat(picture, camera, driven, .{ -250, 250 }, .{ from, to }, grass[number % 2]);
        flat(picture, camera, driven, .{ -4, 4 }, .{ from, to }, stone[number % 2]);
        if (number % 2 == 0) flat(picture, camera, driven, .{ -0.12, 0.12 }, .{ from, to }, paint);
        if (number % 4 == 0) for ([_]f32{ -5.5, 5.2 }) |x| {
            const left = x + bend(driven, from);
            side(picture, camera, .{ .{ left, 0, from }, .{ left, 5, from }, .{ left + 0.3, 5, from }, .{ left + 0.3, 0, from } }, wood);
        };
    }
}

/// How far the road has gone to the side, that far ahead. It bends to the left and to the right as you drive.
fn bend(driven: f32, ahead: f32) f32 {
    return @sin(driven * 0.015) * ahead * ahead * 0.002;
}

/// A piece of ground: from one side to the other, and from near to far.
fn flat(picture: Picture, camera: Camera, driven: f32, x: [2]f32, z: [2]f32, color: Color) void {
    const near_bend = bend(driven, z[0]);
    const far_bend = bend(driven, z[1]);
    side(picture, camera, .{
        .{ x[0] + near_bend, 0, z[0] }, .{ x[0] + far_bend, 0, z[1] },
        .{ x[1] + far_bend, 0, z[1] },  .{ x[1] + near_bend, 0, z[0] },
    }, color);
}

/// Four corners, as two triangles. The fog hides more of it the further away it is.
fn side(picture: Picture, camera: Camera, places: [4]Arrow3, color: Color) void {
    const seen = blend.over(mist, blend.fog(places[0][2], 45), color);
    var corners: [4]fill.Corner = undefined;
    for (&corners, places) |*corner, place| corner.* = .{ .at = camera.see(place) orelse return, .color = seen };
    fill.triangle(picture, corners[0], corners[1], corners[2]);
    fill.triangle(picture, corners[0], corners[2], corners[3]);
}
// #endregion draw

// #region test
test "sky at the top, road at the bottom, wherever you are" {
    const picture: Picture = try .init(std.testing.allocator, 80, 50, paint);
    defer picture.deinit(std.testing.allocator);
    for (0..50) |i| {
        draw(picture, @as(f32, @floatFromInt(i)) * 3.7);
        const up = picture.at(.{ .x = 40, .y = 0 }).?.*;
        const down = picture.at(.{ .x = 45, .y = 49 }).?.*;
        try std.testing.expect(up.b > 200);
        // Grey: the three lights are nearly equal.
        try std.testing.expect(@max(down.r, down.g, down.b) - @min(down.r, down.g, down.b) < 15);
    }
}
// #endregion test
