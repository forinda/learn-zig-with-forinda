//! A road over hills, with pines beside it, in the light of the sun.

const std = @import("std");
const angle = @import("angle.zig");
const ball = @import("ball.zig");
const blend = @import("blend.zig");
const Camera = @import("camera.zig").Camera;
const Color = @import("color.zig").Color;
const DepthPicture = @import("depth.zig").DepthPicture;
const ease = @import("ease.zig");
const lamp_ = @import("lamp.zig");
const light = @import("light.zig");
const Arrow3 = ball.Arrow3;
const Lamp = lamp_.Lamp;

const grass: Color = .{ .r = 95, .g = 150, .b = 70 };
const stone: Color = .{ .r = 105, .g = 105, .b = 112 };
const paint: Color = .{ .r = 245, .g = 245, .b = 235 };
const needles: Color = .{ .r = 50, .g = 110, .b = 70 };

// #region day
/// The colours of one moment: high up in the sky, at the horizon, of the sun, and of the light from around.
const Moment = struct { height: f32, sky: Color, horizon: Color, sun: Color, around: Color };

const moments = [_]Moment{
    .{ .height = -0.25, .sky = hex("0b1026"), .horizon = hex("1c2647"), .sun = hex("000000"), .around = hex("283250") },
    .{ .height = 0, .sky = hex("2c3f70"), .horizon = hex("e88a5a"), .sun = hex("b0562c"), .around = hex("52567a") },
    .{ .height = 0.45, .sky = hex("4f8cdc"), .horizon = hex("cdd9e8"), .sun = hex("fff2dc"), .around = hex("76859c") },
};

fn hex(comptime text: []const u8) Color {
    return comptime Color.parse("#" ++ text) catch unreachable;
}

/// The colours when the sun is that high: a mix of the two moments around it.
fn momentAt(height: f32) Moment {
    if (height <= moments[0].height) return moments[0];
    for (moments[0 .. moments.len - 1], moments[1..]) |a, b| {
        if (height > b.height) continue;
        const t = (height - a.height) / (b.height - a.height);
        return .{
            .height = height,
            .sky = light.mix(a.sky, b.sky, t),
            .horizon = light.mix(a.horizon, b.horizon, t),
            .sun = light.mix(a.sun, b.sun, t),
            .around = light.mix(a.around, b.around, t),
        };
    }
    return moments[moments.len - 1];
}

/// The way to the sun. At 0 degrees it rises on the right, at 90 it's highest, and at 180 it sets on the left.
fn sunAt(degrees: f32) Arrow3 {
    const a = angle.radians(degrees);
    return lamp_.unit(.{ @cos(a) * 0.5, @sin(a), 0.8 });
}
// #endregion day

// #region land
/// The middle of the road, that far along it.
fn middle(z: f32) f32 {
    return 7 * @sin(z * 0.017);
}

/// How high the ground is. The road goes up and down, and away from it there are hills.
fn ground(x: f32, z: f32) f32 {
    const road = 2.4 * @sin(z * 0.035);
    const away = ease.Curve.at(.smooth, std.math.clamp((@abs(x - middle(z)) - 6) / 40, 0, 1));
    return road + away * (7 + 6 * @sin(x * 0.06 + z * 0.03) + 4 * @sin(z * 0.051));
}

/// Straight out of the ground: how much it rises to the right and ahead tells you which way it leans.
fn groundOut(x: f32, z: f32) Arrow3 {
    const e = 0.5;
    const right = (ground(x + e, z) - ground(x - e, z)) / (2 * e);
    const ahead = (ground(x, z + e) - ground(x, z - e)) / (2 * e);
    return lamp_.unit(.{ -right, 1, -ahead });
}
// #endregion land

// #region draw
/// Everything about one picture that stays the same while it's drawn.
const Scene = struct {
    deep: DepthPicture,
    camera: Camera,
    lamp: Lamp,
    horizon: Color,

    /// The light on it, and then the fog in front of it.
    fn corner(scene: Scene, at: Arrow3, out: Arrow3, color: Color) DepthPicture.Corner {
        const lit = scene.lamp.on(color, out);
        const away = @max(0, at[2] - scene.camera.at[2]);
        return .{ .at = at, .color = blend.over(scene.horizon, blend.fog(away, 70), lit) };
    }
};

const strip = 3; // metres
const strips = 70;
/// Where the ground is cut, to the side of the middle of the road.
const cuts = [_]f32{ -130, -90, -62, -44, -30, -20, -12, -4, -0.12, 0.12, 4, 12, 20, 30, 44, 62, 90, 130 };

/// What a driver sees after `driven` metres, with the sun at `degrees`.
pub fn draw(deep: DepthPicture, driven: f32, degrees: f32) void {
    const way = sunAt(degrees);
    const now = momentAt(way[1]);
    const eye: Arrow3 = .{ middle(driven) + 1.5, ground(middle(driven), driven) + 1.7, driven };
    const scene: Scene = .{
        .deep = deep,
        .camera = .of(deep.picture.width, deep.picture.height, eye, 55),
        .lamp = .{ .way = way, .color = now.sun, .around = now.around },
        .horizon = now.horizon,
    };
    paintSky(scene, now);

    const first: usize = @intFromFloat(@floor(driven / strip));
    for (first..first + strips) |number| {
        const near: f32 = @floatFromInt(number * strip);
        for (cuts[0 .. cuts.len - 1], cuts[1..], 0..) |left, right, i| {
            const color = switch (i) {
                8 => if (number % 3 == 0) paint else stone,
                7, 9 => stone,
                else => grass,
            };
            var c: [4]DepthPicture.Corner = undefined;
            for (&c, [4][2]f32{ .{ left, 0 }, .{ left, strip }, .{ right, strip }, .{ right, 0 } }) |*corner, p| {
                // The first strip starts behind you. Cut it off where you begin to see.
                const z = @max(near + p[1], driven + Camera.near + 0.01);
                const x = middle(z) + p[0];
                corner.* = scene.corner(.{ x, ground(x, z), z }, groundOut(x, z), color);
            }
            deep.blended(scene.camera, .{ c[0], c[1], c[2] });
            deep.blended(scene.camera, .{ c[0], c[2], c[3] });
        }
        // Two pines for each strip, at places that look like chance but are always the same.
        for ([_]f32{ -1, 1 }, 0..) |hand, i| {
            const chance = @mod(@sin(@as(f32, @floatFromInt((number % 997) * 2 + i)) * 12.9898) * 437.585, 1);
            const x = middle(near) + hand * (8 + chance * 50);
            pine(scene, .{ x, ground(x, near), near }, 4 + 4 * @mod(chance * 7, 1));
        }
    }
}

/// A pointed hat with 8 sides. The arrows out of it are those of a round one, so it looks round.
fn pine(scene: Scene, foot: Arrow3, height: f32) void {
    const wide = height * 0.28;
    const top = foot + Arrow3{ 0, height, 0 };
    for (0..8) |i| {
        var corners: [3]DepthPicture.Corner = undefined;
        // The two at the bottom, and the top in between.
        for (&corners, [_]f32{ 0, 1, 0.5 }, 0..) |*corner, more, k| {
            const a = angle.radians(45 * (@as(f32, @floatFromInt(i)) + more));
            const out = lamp_.unit(.{ @cos(a), wide / height, @sin(a) });
            const at = if (k == 2) top else foot + Arrow3{ wide * @cos(a), 0, wide * @sin(a) };
            corner.* = scene.corner(at, out, needles);
        }
        scene.deep.blended(scene.camera, corners);
    }
}
// #endregion draw

fn paintSky(scene: Scene, now: Moment) void {
    const picture = scene.deep.picture;
    scene.deep.forget();
    const sun = scene.camera.see(scene.camera.at + scene.lamp.way * @as(Arrow3, @splat(1000)));
    const wide = @as(f32, @floatFromInt(picture.height)) * 0.05;
    for (picture.colors, 0..) |*color, i| {
        const row: f32 = @floatFromInt(i / picture.width);
        const column: f32 = @floatFromInt(i % picture.width);
        const down = @min(1, row / @as(f32, @floatFromInt(scene.camera.middle.y)));
        color.* = light.mix(now.sky, now.horizon, down * down);
        if (sun) |p| {
            const away = std.math.hypot(column - @as(f32, @floatFromInt(p.x)), row - @as(f32, @floatFromInt(p.y)));
            if (away <= wide) color.* = light.mix(hex("ffd9a0"), hex("fffbe8"), std.math.clamp(now.height * 3, 0, 1));
        }
    }
}

// #region test
test "the arrow out of the ground is square to it" {
    for ([_][2]f32{ .{ 3, 10 }, .{ 40, 70 }, .{ -25, 200 } }) |p| {
        const out = groundOut(p[0], p[1]);
        const e = 0.1;
        const right: Arrow3 = .{ 2 * e, ground(p[0] + e, p[1]) - ground(p[0] - e, p[1]), 0 };
        const ahead: Arrow3 = .{ 0, ground(p[0], p[1] + e) - ground(p[0], p[1] - e), 2 * e };
        try std.testing.expectApproxEqAbs(0, ball.dot3(out, right), 0.001);
        try std.testing.expectApproxEqAbs(0, ball.dot3(out, ahead), 0.001);
        try std.testing.expectApproxEqAbs(1, ball.dot3(out, out), 0.001);
    }
}

test "there's ground at your feet, wherever you are" {
    const gpa = std.testing.allocator;
    const deep: DepthPicture = try .init(gpa, 48, 27);
    defer deep.deinit(gpa);
    for (0..60) |i| {
        draw(deep, @as(f32, @floatFromInt(i)) * 3.7, 90);
        for (deep.nearness[48 * 26 ..]) |nearness| try std.testing.expect(nearness > 0);
    }
}

test "at noon it's brighter than at sunset, and at night it's darkest" {
    const gpa = std.testing.allocator;
    const deep: DepthPicture = try .init(gpa, 48, 27);
    defer deep.deinit(gpa);
    var sums: [3]usize = .{ 0, 0, 0 };
    for (&sums, [_]f32{ 270, 178, 90 }) |*sum, degrees| {
        draw(deep, 50, degrees);
        for (deep.picture.colors[48 * 14 ..]) |color| sum.* += @as(usize, color.r) + color.g + color.b;
    }
    try std.testing.expect(sums[0] < sums[1]);
    try std.testing.expect(sums[1] < sums[2]);
}
// #endregion test
