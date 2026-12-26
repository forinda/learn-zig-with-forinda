//! Three planks, each lying over the next one. No order of drawing them is right.

const std = @import("std");
const angle = @import("angle.zig");
const Arrow3 = @import("ball.zig").Arrow3;
const Camera = @import("camera.zig").Camera;
const Color = @import("color.zig").Color;
const cube = @import("cube.zig");
const DepthPicture = @import("depth.zig").DepthPicture;
const light = @import("light.zig");
const turn = @import("turn.zig");

pub const back: Color = .{ .r = 24, .g = 28, .b = 38 };
const colors = [_]Color{ .{ .r = 235, .g = 95, .b = 70 }, .{ .r = 95, .g = 190, .b = 110 }, .{ .r = 80, .g = 140, .b = 235 } };

// #region planks
/// One plank, with everything turned round the upright line by `a`.
pub fn draw(deep: DepthPicture, number: usize, a: f32) void {
    const camera: Camera = .of(deep.picture.width, deep.picture.height, .{ 0, 0, -10.5 }, 45);
    const round = angle.radians(120) * @as(f32, @floatFromInt(number));

    var corners: [8]Arrow3 = undefined;
    for (&corners, 0..) |*corner, i| {
        // As the corners of the cube: bit 0 is right, bit 1 up, and bit 2 is one of the two flat sides.
        const along: f32 = if (i & 1 != 0) 3 else -3;
        const up: f32 = if (i & 2 != 0) 1.6 else 0.6;
        const thick: f32 = if (i & 4 != 0) 0.12 else -0.12;
        // One end is nearer than the other. Then each plank is turned to its place in the ring.
        const flat = turn.turned(.{ .x = along, .y = up }, round);
        const side = turn.turned(.{ .x = flat.x, .y = along * 0.35 + thick }, a);
        corner.* = .{ side.x, flat.y, side.y };
    }

    for (cube.sides, 0..) |s, i| {
        // The narrow sides are darker, so that you can see how thick it is.
        const color = if (i < 2) colors[number] else light.mix(back, colors[number], 0.4);
        deep.triangle(camera, .{ corners[s[0]], corners[s[1]], corners[s[2]] }, color);
        deep.triangle(camera, .{ corners[s[0]], corners[s[2]], corners[s[3]] }, color);
    }
}
// #endregion planks

/// All three, in any order.
pub fn all(deep: DepthPicture, a: f32) void {
    deep.clear(back);
    for (0..3) |number| draw(deep, number, a);
}

// #region test
test "each of them is in front of the next one" {
    const gpa = std.testing.allocator;
    const deep: DepthPicture = try .init(gpa, 200, 200);
    defer deep.deinit(gpa);
    // Draw only two of the three, and see how many pixels each has. The one in front loses none.
    for (0..3) |number| {
        const next = (number + 1) % 3;
        deep.clear(back);
        draw(deep, number, 0);
        const alone = count(deep, number);
        draw(deep, next, 0);
        try std.testing.expectEqual(alone, count(deep, number));

        deep.clear(back);
        draw(deep, next, 0);
        const next_alone = count(deep, next);
        draw(deep, number, 0);
        try std.testing.expect(count(deep, next) < next_alone);
    }
}

fn count(deep: DepthPicture, number: usize) usize {
    var some: usize = 0;
    for (deep.picture.colors) |color| some += @intFromBool(std.meta.eql(color, colors[number]));
    return some;
}
// #endregion test
