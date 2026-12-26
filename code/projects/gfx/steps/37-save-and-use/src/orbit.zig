//! A planet that falls round a sun, one step at a time.

const std = @import("std");
const motion = @import("motion.zig");
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Body = motion.Body;
const Point = @import("geometry.zig").Point;

// #region pull
pub const sun: Point = .{ .x = 0, .y = 0 };

/// Towards the sun, and four times weaker at twice the distance.
pub fn pull(at: Point) Arrow {
    const to_sun = vector.way(at, sun);
    const distance = to_sun.length();
    const strength = 64 / (distance * distance);
    return to_sun.times(strength / distance);
}

/// 4 from the sun, and just fast enough for a circle.
pub const start: Body = .{ .at = .{ .x = 4, .y = 0 }, .speed = .{ .x = 0, .y = 4 } };
/// How long one round takes: the way round, 2 pi × 4, at a speed of 4.
pub const year = 2 * std.math.pi;
// #endregion pull

// #region ways
pub const Way = enum { place_first, speed_first };

pub fn advance(planet: *Body, way: Way, seconds: f32) void {
    const pulled = pull(planet.at);
    switch (way) {
        .place_first => {
            planet.at = vector.moved(planet.at, planet.speed.times(seconds));
            planet.speed = planet.speed.plus(pulled.times(seconds));
        },
        .speed_first => planet.advance(pulled, seconds),
    }
}
// #endregion ways

// #region test
/// The nearest and the furthest it gets from the sun in so many years.
fn range(way: Way, years: usize, steps: usize) [2]f32 {
    var planet = start;
    var near: f32 = 4;
    var far: f32 = 4;
    for (0..years * steps) |_| {
        advance(&planet, way, year / @as(f32, @floatFromInt(steps)));
        const distance = vector.way(sun, planet.at).length();
        near = @min(near, distance);
        far = @max(far, distance);
    }
    return .{ near, far };
}

test "one step by hand" {
    var planet = start;
    advance(&planet, .place_first, 0.5);
    try std.testing.expectEqual(Body{ .at = .{ .x = 4, .y = 2 }, .speed = .{ .x = -2, .y = 4 } }, planet);
    planet = start;
    advance(&planet, .speed_first, 0.5);
    try std.testing.expectEqual(Body{ .at = .{ .x = 3, .y = 2 }, .speed = .{ .x = -2, .y = 4 } }, planet);
}

test "speed first: a circle for a hundred years" {
    const near, const far = range(.speed_first, 100, 100);
    try std.testing.expect(near > 3.8);
    try std.testing.expect(far < 4.2);
}

test "place first: further and further away" {
    try std.testing.expect(range(.place_first, 1, 100)[1] > 4.5);
    try std.testing.expect(range(.place_first, 10, 100)[1] > 8);
}

test "smaller steps only put it off" {
    try std.testing.expect(range(.place_first, 1, 1000)[1] < 4.5);
    try std.testing.expect(range(.place_first, 100, 1000)[1] > 8);
}
// #endregion test
