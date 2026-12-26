//! Did it hit? Circles, boxes, and a ray.

const std = @import("std");
const geometry = @import("geometry.zig");
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Point = geometry.Point;

pub const Circle = struct { at: Point, radius: f32 };

// #region circles
/// Two circles touch if their middles are no further apart than both radii together.
pub fn circles(a: Circle, b: Circle) bool {
    return geometry.within(a.at, b.at, a.radius + b.radius);
}
// #endregion circles

// #region box
/// An upright box, from its lower left corner to its upper right one.
pub const Box = struct {
    low: Point,
    high: Point,

    /// Two boxes touch if they overlap from left to right, and from bottom to top.
    pub fn touches(a: Box, b: Box) bool {
        return a.low.x <= b.high.x and b.low.x <= a.high.x and
            a.low.y <= b.high.y and b.low.y <= a.high.y;
    }

    /// The place in the box that's nearest to `p`: `p` itself, if it's inside.
    pub fn nearest(box: Box, p: Point) Point {
        return .{
            .x = std.math.clamp(p.x, box.low.x, box.high.x),
            .y = std.math.clamp(p.y, box.low.y, box.high.y),
        };
    }
};

/// A circle touches a box if the nearest place in the box is no further away than the radius.
pub fn circleBox(circle: Circle, box: Box) bool {
    return geometry.within(circle.at, box.nearest(circle.at), circle.radius);
}
// #endregion box

// #region ray
/// How far a ray from `from` along `direction` (1 long) goes before it hits the circle, or null if it never does.
pub fn ray(from: Point, direction: Arrow, circle: Circle) ?f32 {
    const there = vector.way(from, circle.at);
    const along = there.dot(direction); // how far to the place beside the middle
    const aside = there.cross(direction); // how far the ray passes from the middle
    const rest = circle.radius * circle.radius - aside * aside;
    if (rest < 0) return null; // it passes by
    const half = @sqrt(rest);
    if (along + half < 0) return null; // the circle is behind
    return @max(0, along - half); // 0 if it starts inside
}
// #endregion ray

// #region bounce
/// The speed after hitting something. `out` is 1 long and points straight out of it.
pub fn bounce(speed: Arrow, out: Arrow) Arrow {
    const outward = speed.dot(out);
    if (outward >= 0) return speed; // already on the way out
    return speed.plus(out.times(-2 * outward));
}
// #endregion bounce

// #region test
const ball: Circle = .{ .at = .{ .x = 5, .y = 0 }, .radius = 2 };
const right: Arrow = .{ .x = 1, .y = 0 };

test "circles: apart, just touching, one inside the other" {
    try std.testing.expect(!circles(ball, .{ .at = .{ .x = 0, .y = 0 }, .radius = 2.9 }));
    try std.testing.expect(circles(ball, .{ .at = .{ .x = 0, .y = 0 }, .radius = 3 }));
    try std.testing.expect(circles(ball, .{ .at = .{ .x = 5, .y = 1 }, .radius = 0.1 }));
}

test "boxes: side by side, above each other, and a cross" {
    const box: Box = .{ .low = .{ .x = 0, .y = 0 }, .high = .{ .x = 4, .y = 2 } };
    try std.testing.expect(!box.touches(.{ .low = .{ .x = 5, .y = 0 }, .high = .{ .x = 6, .y = 2 } }));
    try std.testing.expect(!box.touches(.{ .low = .{ .x = 0, .y = 3 }, .high = .{ .x = 4, .y = 4 } }));
    // No corner of one is inside the other.
    try std.testing.expect(box.touches(.{ .low = .{ .x = 1, .y = -5 }, .high = .{ .x = 2, .y = 5 } }));
}

test "a circle at a box: at a side, past a corner, inside" {
    const box: Box = .{ .low = .{ .x = 0, .y = 0 }, .high = .{ .x = 4, .y = 2 } };
    try std.testing.expect(circleBox(.{ .at = .{ .x = 2, .y = 3 }, .radius = 1 }, box));
    // 0.8 right of the corner and 0.8 above it is 1.13 away.
    try std.testing.expect(!circleBox(.{ .at = .{ .x = 4.8, .y = 2.8 }, .radius = 1 }, box));
    try std.testing.expect(circleBox(.{ .at = .{ .x = 2, .y = 1 }, .radius = 0.1 }, box));
}

test "a ray: straight at it, past it, away from it, from inside" {
    try std.testing.expectEqual(3, ray(.{ .x = 0, .y = 0 }, right, ball));
    try std.testing.expectEqual(null, ray(.{ .x = 0, .y = 2.1 }, right, ball));
    try std.testing.expectEqual(null, ray(.{ .x = 9, .y = 0 }, right, ball));
    try std.testing.expectEqual(0, ray(.{ .x = 5, .y = 1 }, right, ball));
}

test "a ray ends on the edge of the circle" {
    const from: Point = .{ .x = -3, .y = 4 };
    const direction = vector.way(from, .{ .x = 5, .y = 1 }).unit().?;
    const far = ray(from, direction, ball).?;
    const end = vector.moved(from, direction.times(far));
    try std.testing.expectApproxEqAbs(ball.radius, geometry.distance(end, ball.at), 0.0001);
}

test "a bounce keeps the length and turns the part into the wall round" {
    try std.testing.expectEqual(Arrow{ .x = 3, .y = 2 }, bounce(.{ .x = 3, .y = -2 }, .{ .x = 0, .y = 1 }));
    const after = bounce(.{ .x = 1, .y = -2 }, .{ .x = 0.6, .y = 0.8 });
    try std.testing.expectApproxEqAbs(@sqrt(5.0), after.length(), 0.0001);
}
// #endregion test
