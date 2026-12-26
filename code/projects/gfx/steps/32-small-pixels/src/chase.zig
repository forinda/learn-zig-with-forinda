//! A hunter that always moves, and can only turn so fast.

const std = @import("std");
const circle = @import("circle.zig");
const Clock = @import("motion.zig").Clock;
const direction = @import("direction.zig");
const geometry = @import("geometry.zig");
const vector = @import("vector.zig");
const Point = geometry.Point;

// #region hunter
pub const Hunter = struct {
    at: Point,
    /// Where it's looking, in radians.
    looks: f32,
    /// In steps a second.
    speed: f32,
    /// How far it can turn in a second, in radians.
    agility: f32,

    pub fn advance(hunter: *Hunter, target: Point, seconds: f32) void {
        const wanted = direction.turn(hunter.looks, direction.towards(hunter.at, target));
        const most = hunter.agility * seconds;
        hunter.looks += std.math.clamp(wanted, -most, most);
        hunter.at = circle.pointAt(hunter.at, hunter.speed * seconds, hunter.looks);
    }

    /// The radius of the tightest circle it can go in.
    pub fn tightest(hunter: Hunter) f32 {
        return hunter.speed / hunter.agility;
    }
};
// #endregion hunter

// #region lead
/// Where to aim at something that moves: where it will be when you get there, at `speed`.
pub fn lead(from: Point, speed: f32, target: Point, target_speed: vector.Arrow) Point {
    const seconds = geometry.distance(from, target) / speed;
    return vector.moved(target, target_speed.times(seconds));
}
// #endregion lead

// #region test
/// The nearest a hunter gets to a target 2 to its left, in ten seconds.
fn nearest(agility: f32) f32 {
    var hunter: Hunter = .{ .at = .{ .x = 0, .y = 0 }, .looks = 0, .speed = 4, .agility = agility };
    const target: Point = .{ .x = 0, .y = 2 };
    var near: f32 = 2;
    for (0..10 * 128) |_| {
        hunter.advance(target, Clock.step);
        near = @min(near, geometry.distance(hunter.at, target));
    }
    return near;
}

test "inside its tightest circle, it can't get you" {
    try std.testing.expect(nearest(2) > 1.9); // it goes round and round, 2 away
    try std.testing.expect(nearest(8) < 0.1);
}

test "it turns the short way round, across the back" {
    var hunter: Hunter = .{ .at = .{ .x = 0, .y = 0 }, .looks = 3, .speed = 0, .agility = 1 };
    hunter.advance(.{ .x = -5, .y = -1 }, 0.1); // at about -2.94, which is 0.34 further on from 3
    try std.testing.expectApproxEqAbs(3.1, hunter.looks, 0.0001);
}

test "lead: 6 away at a speed of 3 is two seconds" {
    const aim = lead(.{ .x = 0, .y = 0 }, 3, .{ .x = 6, .y = 0 }, .{ .x = 0, .y = 1.5 });
    try std.testing.expectEqual(Point{ .x = 6, .y = 3 }, aim);
}
// #endregion test
